import Foundation
import Testing
import UIKit

@testable import Lookout

struct TokensTests {
  @Test func everyTokenTheAppUsesIsInTheBundledTokens() {
    let tokens = Tokens.bundled
    for token in ColorToken.allCases { #expect(tokens.colors[token.rawValue] != nil) }
    for token in TypeToken.allCases { #expect(tokens.types[token.rawValue] != nil) }
    for token in LengthToken.allCases { #expect(tokens.lengths[token.rawValue] != nil) }
  }

  @Test func readsTokenValuesAsTheWebDoes() {
    let tokens = Tokens.bundled
    #expect(tokens.type(.displayPhone) == .init(size: 84, weight: 300, tracking: -0.05))
    #expect(tokens.length(.gutter) == 16)
    #expect(tokens.colors["now"] == .init(dark: "#f2a65e", light: "#a74b11"))
  }

  @Test func registersLexend() {
    #expect(UIFont.familyNames.contains(Lexend.family))
  }
}
