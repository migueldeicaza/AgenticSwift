import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

#if canImport(AgenticSwiftMacros)
import AgenticSwiftMacros

let testMacros: [String: Macro.Type] = [
    "ai": AIMacro.self,
]
#endif

final class AgenticSwiftTests: XCTestCase {
    override func setUp() {
        super.setUp()
        #if canImport(AgenticSwiftMacros)
        AIBodyGeneratorRegistry.shared = StubGenerator(
            body: """
            guard let minimum = array.min(), let maximum = array.max() else {
                fatalError("array must not be empty")
            }
            return (minimum, maximum)
            """
        )
        #endif
    }

    override func tearDown() {
        #if canImport(AgenticSwiftMacros)
        AIBodyGeneratorRegistry.shared = CodexCLIClient()
        #endif
        super.tearDown()
    }

    func testAIMacroExpandsFunctionBody() throws {
        #if canImport(AgenticSwiftMacros)
        assertMacroExpansion(
            """
            @ai("return the minimum and maximum elements in the array")
            func getMinMax(on array: [Int]) -> (Int, Int)
            """,
            expandedSource: """

            func getMinMax(on array: [Int]) -> (Int, Int) {
                guard let minimum = array.min(), let maximum = array.max() else {
                    fatalError("array must not be empty")
                }
                return (minimum, maximum)
            }
            """,
            macros: testMacros
        )
        #else
        throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAIMacroRequiresStringLiteralPrompt() throws {
        #if canImport(AgenticSwiftMacros)
        assertMacroExpansion(
            """
            @ai(prompt)
            func answer() -> Int
            """,
            expandedSource: """

            func answer() -> Int
            """,
            diagnostics: [
                DiagnosticSpec(message: "@ai requires a string literal prompt", line: 1, column: 1)
            ],
            macros: testMacros
        )
        #else
        throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }
}

#if canImport(AgenticSwiftMacros)
private struct StubGenerator: AIBodyGenerating {
    var body: String

    func generateBody(for request: AIBodyGenerationRequest) throws -> String {
        XCTAssertEqual(request.userPrompt, "return the minimum and maximum elements in the array")
        XCTAssertEqual(request.functionSignature, "func getMinMax(on array: [Int]) -> (Int, Int)")
        return body
    }
}
#endif
