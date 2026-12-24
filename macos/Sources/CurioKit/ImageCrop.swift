import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Searching by part of a photo: the geometry of the dragged area, and the
/// picture file cut from it that the search is then run with.
public enum ImageCrop {
  /// A drag smaller than this, in points, is a slip of the hand, not a choice.
  public static let minimumSide: CGFloat = 12
  /// Plenty for any search model's input, and quick to cut from a large photo.
  static let maxPixel = 2048

  /// Where a picture of `image` size is drawn when fitted, centred, in `container`.
  public static func fitted(_ image: CGSize, in container: CGSize) -> CGRect {
    guard image.width > 0, image.height > 0, container.width > 0, container.height > 0 else { return .zero }
    let scale = min(container.width / image.width, container.height / image.height)
    let size = CGSize(width: image.width * scale, height: image.height * scale)
    return CGRect(
      x: (container.width - size.width) / 2, y: (container.height - size.height) / 2,
      width: size.width, height: size.height)
  }

  /// The dragged rectangle, kept inside the picture.
  public static func selection(from start: CGPoint, to end: CGPoint, within picture: CGRect) -> CGRect {
    CGRect(
      x: min(start.x, end.x), y: min(start.y, end.y), width: abs(end.x - start.x),
      height: abs(end.y - start.y)
    ).intersection(picture)
  }

  /// `selection` as fractions of the picture (0…1, origin at its top left);
  /// nil when it is too small to have been meant.
  public static func unit(_ selection: CGRect, in picture: CGRect) -> CGRect? {
    guard !selection.isNull, selection.width >= minimumSide, selection.height >= minimumSide,
      picture.width > 0, picture.height > 0
    else { return nil }
    return CGRect(
      x: (selection.minX - picture.minX) / picture.width,
      y: (selection.minY - picture.minY) / picture.height,
      width: selection.width / picture.width, height: selection.height / picture.height)
  }

  /// Writes the `region` of the image at `source` (fractions, origin top left,
  /// as the picture is shown: rotation applied) to `destination` as a PNG.
  public static func write(_ region: CGRect, of source: URL, to destination: URL) throws {
    let failure = EngineError.failed("That part of the image could not be read.")
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixel,
    ]
    guard let reader = CGImageSourceCreateWithURL(source as CFURL, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(reader, 0, options as CFDictionary)
    else { throw failure }
    let width = CGFloat(image.width)
    let height = CGFloat(image.height)
    let pixels = CGRect(
      x: region.minX * width, y: region.minY * height, width: region.width * width,
      height: region.height * height
    ).integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
    guard pixels.width >= 1, pixels.height >= 1, let cut = image.cropping(to: pixels),
      let writer = CGImageDestinationCreateWithURL(
        destination as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw failure }
    CGImageDestinationAddImage(writer, cut, nil)
    guard CGImageDestinationFinalize(writer) else { throw failure }
  }
}
