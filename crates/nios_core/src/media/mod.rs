pub mod sanitize;
pub mod sanitize_image;
pub mod sanitize_pdf;

use std::io::Cursor;

use fast_image_resize::images::Image;
use fast_image_resize::{FilterType, IntoImageView, ResizeAlg, ResizeOptions, Resizer};
use image::codecs::jpeg::JpegEncoder;
use image::{DynamicImage, ImageDecoder, ImageReader, RgbImage};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum MediaError {
    #[error("Invalid target bounds {width}x{height}")]
    InvalidDimensions { width: u32, height: u32 },
    #[error("Empty image payload")]
    EmptyInput,
    #[error("Image decode failed: {0}")]
    Decode(String),
    #[error("Image resize failed: {0}")]
    Resize(String),
    #[error("Image encode failed: {0}")]
    Encode(String),
}

/// Computes `fit-inside` bounds without upscaling images smaller than `max_width x max_height`.
fn target_dimensions(src_w: u32, src_h: u32, max_w: u32, max_h: u32) -> (u32, u32) {
    if src_w <= max_w && src_h <= max_h {
        return (src_w, src_h);
    }
    let ratio_w = f64::from(max_w) / f64::from(src_w);
    let ratio_h = f64::from(max_h) / f64::from(src_h);
    let scale = ratio_w.min(ratio_h);
    let dst_w = (f64::from(src_w) * scale).round().max(1.0) as u32;
    let dst_h = (f64::from(src_h) * scale).round().max(1.0) as u32;
    (dst_w.min(max_w), dst_h.min(max_h))
}

/// Composites an RGBA buffer onto an opaque white background before JPEG encoding.
fn flatten_rgba_on_white(rgba: &[u8], width: u32, height: u32) -> RgbImage {
    let mut rgb = Vec::with_capacity((width as usize) * (height as usize) * 3);
    for px in rgba.chunks_exact(4) {
        let a = u16::from(px[3]);
        if a == 255 {
            rgb.push(px[0]);
            rgb.push(px[1]);
            rgb.push(px[2]);
        } else if a == 0 {
            rgb.extend_from_slice(&[255, 255, 255]);
        } else {
            let inv = 255 - a;
            let r = ((u16::from(px[0]) * a + 255 * inv + 127) / 255) as u8;
            let g = ((u16::from(px[1]) * a + 255 * inv + 127) / 255) as u8;
            let b = ((u16::from(px[2]) * a + 255 * inv + 127) / 255) as u8;
            rgb.push(r);
            rgb.push(g);
            rgb.push(b);
        }
    }
    RgbImage::from_raw(width, height, rgb).expect("RGB buffer length matches dimensions")
}

/// Decodes an image (`JPEG`/`PNG`/`WebP`/`GIF`), applies EXIF orientation if present,
/// downscales to fit `[max_width x max_height]` via SIMD `fast_image_resize` when oversized,
/// and encodes JPEG at `quality` (`1..=100`).
pub fn compress_image_bytes(
    bytes: &[u8],
    max_width: u32,
    max_height: u32,
    quality: u8,
) -> Result<Vec<u8>, MediaError> {
    if bytes.is_empty() {
        return Err(MediaError::EmptyInput);
    }
    if max_width == 0 || max_height == 0 {
        return Err(MediaError::InvalidDimensions {
            width: max_width,
            height: max_height,
        });
    }

    let reader = ImageReader::new(Cursor::new(bytes))
        .with_guessed_format()
        .map_err(|err| MediaError::Decode(err.to_string()))?;

    let mut decoder = reader
        .into_decoder()
        .map_err(|err| MediaError::Decode(err.to_string()))?;
    let orientation = decoder.orientation().ok();
    let mut img = DynamicImage::from_decoder(decoder)
        .map_err(|err| MediaError::Decode(err.to_string()))?;
    if let Some(orient) = orientation {
        img.apply_orientation(orient);
    }

    let src_w = img.width();
    let src_h = img.height();
    let (dst_w, dst_h) = target_dimensions(src_w, src_h, max_width, max_height);

    let rgb_image: RgbImage = if dst_w != src_w || dst_h != src_h {
        let pixel_type = img
            .pixel_type()
            .ok_or_else(|| MediaError::Resize("Unsupported pixel layout".to_owned()))?;
        let mut dst = Image::new(dst_w, dst_h, pixel_type);
        let mut resizer = Resizer::new();
        resizer
            .resize(
                &img,
                &mut dst,
                &ResizeOptions::new().resize_alg(ResizeAlg::Convolution(FilterType::Lanczos3)),
            )
            .map_err(|err| MediaError::Resize(err.to_string()))?;

        if pixel_type == fast_image_resize::PixelType::U8x4 {
            flatten_rgba_on_white(dst.buffer(), dst_w, dst_h)
        } else {
            let resized_dyn = match pixel_type {
                fast_image_resize::PixelType::U8x3 => DynamicImage::ImageRgb8(
                    RgbImage::from_raw(dst_w, dst_h, dst.into_vec())
                        .ok_or_else(|| MediaError::Resize("Invalid U8x3 buffer".to_owned()))?,
                ),
                _ => {
                    let rgba = img.resize_exact(dst_w, dst_h, image::imageops::FilterType::CatmullRom);
                    return encode_jpeg(&rgba.to_rgb8(), quality);
                }
            };
            resized_dyn.into_rgb8()
        }
    } else if img.color().has_alpha() {
        let rgba = img.into_rgba8();
        flatten_rgba_on_white(rgba.as_raw(), dst_w, dst_h)
    } else {
        img.into_rgb8()
    };

    encode_jpeg(&rgb_image, quality)
}

fn encode_jpeg(rgb: &RgbImage, quality: u8) -> Result<Vec<u8>, MediaError> {
    let clamped_quality = quality.clamp(1, 100);
    let mut out = Vec::with_capacity((rgb.width() as usize * rgb.height() as usize) / 8 + 1024);
    let mut encoder = JpegEncoder::new_with_quality(&mut out, clamped_quality);
    encoder
        .encode_image(rgb)
        .map_err(|err| MediaError::Encode(err.to_string()))?;
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::compress_image_bytes;
    use image::{ImageFormat, Rgba, RgbaImage};
    use std::io::Cursor;

    #[test]
    fn downscales_and_flattens_png_to_jpeg() {
        let mut src = RgbaImage::new(2400, 1200);
        for (x, y, px) in src.enumerate_pixels_mut() {
            *px = Rgba([(x % 255) as u8, (y % 255) as u8, 120, if x < 100 { 0 } else { 255 }]);
        }
        let mut png_bytes = Vec::new();
        src.write_to(&mut Cursor::new(&mut png_bytes), ImageFormat::Png)
            .unwrap();

        let compressed = compress_image_bytes(&png_bytes, 1200, 1200, 80).unwrap();
        let decoded = image::load_from_memory(&compressed).unwrap();
        assert_eq!(decoded.width(), 1200);
        assert_eq!(decoded.height(), 600);
        // Transparent top-left region flattened to near-white instead of black.
        assert!(decoded.to_rgb8().get_pixel(0, 0).0[0] > 240);
    }
}
