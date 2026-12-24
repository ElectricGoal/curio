import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import CurioKit

final class ImageCropTests: XCTestCase {
  func testAPictureIsFittedAndCentredInItsContainer() {
    // Wide picture in a square: full width, centred top to bottom.
    XCTAssertEqual(
      ImageCrop.fitted(CGSize(width: 400, height: 200), in: CGSize(width: 100, height: 100)),
      CGRect(x: 0, y: 25, width: 100, height: 50))
    // Tall picture in a wide container: full height, centred left to right.
    XCTAssertEqual(
      ImageCrop.fitted(CGSize(width: 100, height: 200), in: CGSize(width: 300, height: 100)),
      CGRect(x: 125, y: 0, width: 50, height: 100))
    XCTAssertEqual(ImageCrop.fitted(.zero, in: CGSize(width: 10, height: 10)), .zero)
  }

  func testADragBecomesFractionsOfThePictureWhicheverWayItWasDrawn() throws {
    let picture = CGRect(x: 0, y: 25, width: 100, height: 50)
    // Dragged up and to the left, and past the picture's edge: kept inside it.
    let dragged = ImageCrop.selection(
      from: CGPoint(x: 100, y: 90), to: CGPoint(x: 50, y: 50), within: picture)
    XCTAssertEqual(dragged, CGRect(x: 50, y: 50, width: 50, height: 25))
    XCTAssertEqual(
      try XCTUnwrap(ImageCrop.unit(dragged, in: picture)), CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5))
  }

  func testASlipOfTheHandOrADragOutsideThePictureChoosesNothing() {
    let picture = CGRect(x: 0, y: 25, width: 100, height: 50)
    let slip = ImageCrop.selection(from: CGPoint(x: 10, y: 30), to: CGPoint(x: 14, y: 60), within: picture)
    XCTAssertNil(ImageCrop.unit(slip, in: picture))
    let outside = ImageCrop.selection(from: CGPoint(x: 10, y: 0), to: CGPoint(x: 60, y: 20), within: picture)
    XCTAssertNil(ImageCrop.unit(outside, in: picture))
  }

  func testTheChosenPartIsWrittenAsItsOwnPicture() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    // Red on the left half, blue on the right.
    let source = directory.appendingPathComponent("two.png")
    let context = try XCTUnwrap(
      CGContext(
        data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 160,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
    context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    context.fill(CGRect(x: 20, y: 0, width: 20, height: 20))
    let writer = try XCTUnwrap(
      CGImageDestinationCreateWithURL(source as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(writer, try XCTUnwrap(context.makeImage()), nil)
    XCTAssertTrue(CGImageDestinationFinalize(writer))

    let cut = directory.appendingPathComponent("cut.png")
    try ImageCrop.write(CGRect(x: 0.5, y: 0, width: 0.5, height: 1), of: source, to: cut)

    let prepared = try ImagePreprocessor.prepare(cut, side: 4)
    XCTAssertEqual(prepared.width, 20)
    XCTAssertEqual(prepared.height, 20)
    // Planes are red, green, blue: the right half is all blue.
    XCTAssertEqual(prepared.tensor[0], 0, accuracy: 0.02)
    XCTAssertEqual(prepared.tensor[2 * 16], 1, accuracy: 0.02)

    XCTAssertThrowsError(
      try ImageCrop.write(CGRect(x: 0, y: 0, width: 1, height: 1), of: directory.appendingPathComponent("none.png"), to: cut))
    XCTAssertThrowsError(
      try ImageCrop.write(CGRect(x: 2, y: 2, width: 1, height: 1), of: source, to: cut), "nothing of the picture is in it")
  }
}
