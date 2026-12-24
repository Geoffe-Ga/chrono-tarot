import Foundation
import Testing
import TestSupport
@testable import DesignSystem

/// Card art is decoded at display size, off the main actor (DATA-3).
struct CardImageDecoderTests {
  // MARK: Internal

  @Test
  func `a card is decoded no larger than the size asked for, keeping its proportions`() async throws {
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: 100)
    #expect(max(image.pixelWidth, image.pixelHeight) <= 100)
    #expect(image.pixelHeight > image.pixelWidth, "an 11:19 card stays taller than it is wide")
  }

  @Test
  func `a card is never enlarged past its own size`() async throws {
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: 4000)
    #expect(image.pixelWidth == 308)
    #expect(image.pixelHeight == 532)
  }

  @Test(arguments: [-1, 0, 1, CardImageDecoder.minimumPixelSize - 1])
  func `a size below the minimum is a typed error, never an unbounded or failed decode`(size: Int) async {
    await #expect(throws: CardImageError.tooSmall(size)) {
      try await CardImageDecoder().decode(Self.card, maxPixelSize: size)
    }
  }

  @Test
  func `the minimum size decodes within it`() async throws {
    let size = CardImageDecoder.minimumPixelSize
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: size)
    #expect(max(image.pixelWidth, image.pixelHeight) <= size)
  }

  // A file the decoder cannot read is unreadable; a file it can read that
  // holds no image is undecodable. The tests below pin each case exactly,
  // on files of their own, so the case is the same on every OS whatever
  // ImageIO makes of an empty file (#203).

  @Test
  func `a file that does not exist is unreadable`() async {
    let missing = Self.temporaryURL(named: "missing.heic")
    await #expect(throws: CardImageError.unreadable(missing)) {
      try await CardImageDecoder().decode(missing, maxPixelSize: 100)
    }
  }

  @Test
  func `a file the decoder has no permission to read is unreadable`() async throws {
    let locked = try Self.temporaryFile(named: "locked.heic", holding: Data(contentsOf: Self.card))
    try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path(percentEncoded: false))
    try #require(
      !FileManager.default.isReadableFile(atPath: locked.path(percentEncoded: false)),
      "the test needs a file it cannot read",
    )
    await #expect(throws: CardImageError.unreadable(locked)) {
      try await CardImageDecoder().decode(locked, maxPixelSize: 100)
    }
    try FileManager.default.removeItem(at: locked)
  }

  @Test
  func `an empty file is undecodable`() async throws {
    let empty = try Self.temporaryFile(named: "empty.heic", holding: Data())
    await #expect(throws: CardImageError.undecodable(empty)) {
      try await CardImageDecoder().decode(empty, maxPixelSize: 100)
    }
    try FileManager.default.removeItem(at: empty)
  }

  @Test
  func `a file of bytes that are not an image is undecodable`() async throws {
    let garbage = try Self.temporaryFile(named: "garbage.heic", holding: Data("not an image".utf8))
    await #expect(throws: CardImageError.undecodable(garbage)) {
      try await CardImageDecoder().decode(garbage, maxPixelSize: 100)
    }
    try FileManager.default.removeItem(at: garbage)
  }

  /// A directory can be read but is no image. ImageIO refuses to open one,
  /// which is the path an empty file takes on watchOS 27, so this pins that
  /// path on every OS.
  @Test
  func `a directory is undecodable`() async throws {
    let directory = Self.temporaryURL(named: "directory.heic")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    await #expect(throws: CardImageError.undecodable(directory)) {
      try await CardImageDecoder().decode(directory, maxPixelSize: 100)
    }
    try FileManager.default.removeItem(at: directory)
  }

  @Test
  func `a readable copy of a card decodes`() async throws {
    let copy = try Self.temporaryFile(named: "card.heic", holding: Data(contentsOf: Self.card))
    let image = try await CardImageDecoder().decode(copy, maxPixelSize: 100)
    #expect(image.pixelHeight == 100)
    #expect(image.pixelWidth < image.pixelHeight)
    try FileManager.default.removeItem(at: copy)
  }

  // MARK: Private

  /// A real 308 × 532 card from the development pack.
  private static let card = Repository.developmentDecks.appending(path: "development/cards/major.00.heic")

  /// A URL in the test process's temporary directory that no other test
  /// names, so tests that run in parallel never share a file.
  private static func temporaryURL(named name: String) -> URL {
    FileManager.default.temporaryDirectory.appending(path: "CardImageDecoderTests-\(UUID().uuidString)-\(name)")
  }

  /// Writes `contents` to a file of its own.
  private static func temporaryFile(named name: String, holding contents: Data) throws -> URL {
    let url = temporaryURL(named: name)
    try contents.write(to: url)
    return url
  }
}
