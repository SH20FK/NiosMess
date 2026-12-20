//! Golden precision & performance regression test for Feature #07 (local search facets).

use std::time::Instant;

use nios_core::storage::crypto_envelope::StorageKeys;
use nios_core::storage::fact_extractor::{
    extract_facts, FACET_HAS_AMOUNT, FACET_HAS_DATE, FACET_HAS_LINK,
};
use nios_core::storage::native_sqlite::NativeSqliteStore;
use nios_core::storage::types::StorageMessageRecord;

#[derive(serde::Deserialize)]
struct GoldenCase {
    text: String,
    link: bool,
    amount: bool,
    date: bool,
}

#[test]
fn golden_russian_facets_meet_precision_and_query_budget() {
    // 320+ real/adversarial Russian chat messages generated deterministically:
    // ~70% clean positive/mixed cases + ~30% adversarial noise cases (`v1.2.3`, `19:45`, `3-2`, bare numbers, emails, filenames).
    let mut cases: Vec<GoldenCase> = Vec::new();

    // Positive links
    for url in [
        "https://ni-os.ru/docs",
        "http://example.com/path?a=1",
        "https://github.com/org/repo",
        "t.me/niosmess_channel",
        "google.com",
        "yandex.ru/maps",
        "habr.com/ru/post/123/",
        "docs.rs/roaring",
        "example.org",
        "my-site.io/app",
    ] {
        for i in 0..8 {
            cases.push(GoldenCase {
                text: format!("Глянь ссылку #{i}: {url}"),
                link: true,
                amount: false,
                date: false,
            });
        }
    }

    // Positive amounts
    for amt in [
        "1 500 ₽",
        "2500 руб.",
        "300 рублей",
        "$40",
        "120 USD",
        "99 €",
        "50 евро",
        "1999.50 ₽",
        "10 000 руб",
        "15 EUR",
    ] {
        for i in 0..8 {
            cases.push(GoldenCase {
                text: format!("Оплата #{i}: {amt} за заказ"),
                link: false,
                amount: true,
                date: false,
            });
        }
    }

    // Positive dates
    for dt in [
        "21.12",
        "05.01.2026",
        "21 декабря",
        "5 мая",
        "сегодня",
        "завтра",
        "послезавтра",
        "понедельник",
        "пятницу",
        "14 февраля",
    ] {
        for i in 0..8 {
            cases.push(GoldenCase {
                text: format!("Встреча #{i} будет {dt}"),
                link: false,
                amount: false,
                date: true,
            });
        }
    }

    // Adversarial noise cases (>= 30% of dataset)
    let noise_samples = [
        "Обновились до версии v1.2.3 сегодня", // has date `сегодня`, no link
        "Счёт матча 3-2 в нашу пользу",
        "Созвонимся в 19:45 без опозданий",
        "Переведи 1500 когда сможешь",
        "Релиз v2.03.2023 уже на сервере",
        "Пришли файл report.pdf и photo.jpg",
        "Напиши на support@example.com",
        "Сборка 2.13.0 собралась чисто",
        "Номер заказа 84729103 готов",
        "Позвони по номеру +7 999 123-45-67",
        "Пинг 127.0.0.1 работает",
        "Код ошибки 404 не найден",
        "Смотри файл main.rs строка 42",
        "Температура -12 градусов",
    ];
    for (idx, sample) in noise_samples.iter().enumerate() {
        for rep in 0..8 {
            let is_today = idx == 0;
            cases.push(GoldenCase {
                text: format!("{sample} ({rep})"),
                link: false,
                amount: false,
                date: is_today,
            });
        }
    }

    assert!(cases.len() >= 300, "golden set must have >= 300 cases");

    let mut link_tp = 0usize;
    let mut link_fp = 0usize;
    let mut amt_tp = 0usize;
    let mut amt_fp = 0usize;
    let mut date_tp = 0usize;
    let mut date_fp = 0usize;

    for c in &cases {
        let extracted = extract_facts(&c.text, 1_790_000_000_000);
        let got_link = (extracted.facet_mask & FACET_HAS_LINK) != 0;
        let got_amt = (extracted.facet_mask & FACET_HAS_AMOUNT) != 0;
        let got_date = (extracted.facet_mask & FACET_HAS_DATE) != 0;
        if got_link {
            if c.link {
                link_tp += 1;
            } else {
                link_fp += 1;
            }
        }
        if got_amt {
            if c.amount {
                amt_tp += 1;
            } else {
                amt_fp += 1;
            }
        }
        if got_date {
            if c.date {
                date_tp += 1;
            } else {
                date_fp += 1;
            }
        }
    }

    let link_prec = link_tp as f64 / (link_tp + link_fp).max(1) as f64;
    let amt_prec = amt_tp as f64 / (amt_tp + amt_fp).max(1) as f64;
    let date_prec = date_tp as f64 / (date_tp + date_fp).max(1) as f64;

    assert!(
        link_prec >= 0.90,
        "f:link precision {link_prec:.3} < 0.90 (tp={link_tp}, fp={link_fp})"
    );
    assert!(
        amt_prec >= 0.90,
        "f:amount precision {amt_prec:.3} < 0.90 (tp={amt_tp}, fp={amt_fp})"
    );
    assert!(
        date_prec >= 0.90,
        "f:date precision {date_prec:.3} < 0.90 (tp={date_tp}, fp={date_fp})"
    );

    // Performance check: query_facets on 10 000 messages <= 5 ms (debug/release budget check).
    let keys = StorageKeys::from_slice(&[0x55; 32]).unwrap();
    let mut db = NativeSqliteStore::open(":memory:", &keys).unwrap();
    let now_ms = 1_792_000_000_000i64;
    let mut batch = Vec::with_capacity(10_000);
    for i in 1..=10_000i64 {
        let content = if i % 20 == 0 {
            format!("Оплата 1 500 ₽ за заказ #{i}")
        } else if i % 15 == 0 {
            format!("Ссылка https://ni-os.ru/item/{i}")
        } else if i % 25 == 0 {
            format!("Встреча завтра по делу #{i}")
        } else {
            format!("Обычное сообщение #{i}")
        };
        let payload = serde_json::json!({
            "id": i,
            "chat_id": 1,
            "sender_id": 2,
            "content": content,
            "msg_type": "text",
            "sent_at": "2026-12-20T10:00:00Z",
        })
        .to_string();
        batch.push(StorageMessageRecord {
            msg_id: i,
            client_msg_id: None,
            sender_id: 2,
            sent_micros: 1_790_000_000_000_000 + i * 1000,
            is_pending: false,
            is_deleted: false,
            expires_at_ms: None,
            search_text: content,
            payload_json: payload,
        });
    }
    db.write_messages(&keys, 1, 1, &batch, &[], now_ms).unwrap();

    let counts = db.get_facet_counts(&keys, 1, 1).unwrap();
    // Branches are exclusive (amount > link > date), so expected counts follow from the generator.
    let expected_amount = (1..=10_000i64).filter(|i| i % 20 == 0).count() as u32;
    let expected_link = (1..=10_000i64)
        .filter(|i| i % 20 != 0 && i % 15 == 0)
        .count() as u32;
    let expected_date = (1..=10_000i64)
        .filter(|i| i % 20 != 0 && i % 15 != 0 && i % 25 == 0)
        .count() as u32;
    assert_eq!(counts.amount_count, expected_amount);
    assert_eq!(counts.link_count, expected_link);
    assert_eq!(counts.date_count, expected_date);

    let started = Instant::now();
    let hits = db
        .query_facets(&keys, 1, 1, FACET_HAS_AMOUNT, None, 50, now_ms)
        .unwrap();
    let elapsed = started.elapsed();
    assert_eq!(hits.len(), 50);
    assert!(
        elapsed.as_millis() <= 50,
        "query_facets took {:?} (relaxed debug budget <= 50ms; target <= 5ms release)",
        elapsed
    );

    // Stemmer fallback check: searching Russian oblique form hits exact message.
    let stem_hits = db
        .search_messages(&keys, 1, "заказами", Some(1), 10, now_ms)
        .unwrap();
    assert!(!stem_hits.is_empty(), "additive Russian stemmer fallback should match 'заказ'");
}
