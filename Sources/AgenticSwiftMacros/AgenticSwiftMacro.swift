import Foundation
import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct AIBodyGenerationRequest: Sendable {
    public let userPrompt: String
    public let functionSignature: String
    public let attachedDeclaration: String

    public init(userPrompt: String, functionSignature: String, attachedDeclaration: String) {
        self.userPrompt = userPrompt
        self.functionSignature = functionSignature
        self.attachedDeclaration = attachedDeclaration
    }
}

public protocol AIBodyGenerating: Sendable {
    func generateBody(for request: AIBodyGenerationRequest) throws -> String
}

public enum AIBodyGeneratorRegistry {
    nonisolated(unsafe) public static var shared: any AIBodyGenerating = CodexCLIClient()
}

public struct CodexCLIClient: AIBodyGenerating {
    public var executable: String
    public var extraArguments: [String]
    public var timeoutSeconds: TimeInterval

    public init(
        executable: String = ProcessInfo.processInfo.environment["AI_MACRO_CODEGEN_EXECUTABLE"] ?? "codex",
        extraArguments: [String] = CodexCLIClient.defaultExtraArguments,
        timeoutSeconds: TimeInterval = CodexCLIClient.defaultTimeoutSeconds
    ) {
        self.executable = executable
        self.extraArguments = extraArguments
        self.timeoutSeconds = timeoutSeconds
    }

    public func generateBody(for request: AIBodyGenerationRequest) throws -> String {
        let outputFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("ai-macro-\(UUID().uuidString).swift")
        defer { try? FileManager.default.removeItem(at: outputFile) }

        let process = Process()
        let executableURL: URL
        var arguments: [String]

        if executable.contains("/") {
            executableURL = URL(fileURLWithPath: executable)
            arguments = commandArguments(outputFile: outputFile)
        } else {
            executableURL = URL(fileURLWithPath: "/usr/bin/env")
            arguments = [executable] + commandArguments(outputFile: outputFile)
        }

        let stdout = Pipe()
        let stderr = Pipe()
        let stdin = Pipe()

        process.executableURL = executableURL
        process.arguments = arguments
        process.standardOutput = stdout
        process.standardError = stderr
        process.standardInput = stdin

        try process.run()
        stdin.fileHandleForWriting.write(prompt(for: request).data(using: .utf8) ?? Data())
        try stdin.fileHandleForWriting.close()

        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }

        if process.isRunning {
            process.terminate()
            throw MacroExpansionErrorMessage("Codex generation timed out after \(Int(timeoutSeconds)) seconds")
        }

        let stdoutText = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let stderrText = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            let detail = stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
            throw MacroExpansionErrorMessage("Codex generation failed: \(detail.isEmpty ? "exit \(process.terminationStatus)" : detail)")
        }

        let fileText = (try? String(contentsOf: outputFile, encoding: .utf8)) ?? ""
        let generated = fileText.isEmpty ? stdoutText : fileText
        let body = generated.removingMarkdownCodeFence().trimmingCharacters(in: .whitespacesAndNewlines)

        guard !body.isEmpty else {
            throw MacroExpansionErrorMessage("Codex returned an empty function body")
        }

        return body
    }

    private func commandArguments(outputFile: URL) -> [String] {
        let baseArguments = [
            "exec",
            "--skip-git-repo-check",
            "--ephemeral",
            "--sandbox", "read-only",
            "--ask-for-approval", "never",
            "--output-last-message", outputFile.path,
        ]
        return baseArguments + extraArguments + ["-"]
    }

    private func prompt(for request: AIBodyGenerationRequest) -> String {
        """
        Generate the Swift implementation body for this function.

        Return only Swift statements that belong inside the function body.
        Do not return Markdown, code fences, imports, explanations, the function declaration, or surrounding braces.

        User request:
        \(request.userPrompt)

        Function signature:
        \(request.functionSignature)

        Attached declaration:
        \(request.attachedDeclaration)
        """
    }

    public static var defaultExtraArguments: [String] {
        let raw = ProcessInfo.processInfo.environment["AI_MACRO_CODEGEN_EXTRA_ARGUMENTS"] ?? ""
        return raw.split(separator: " ").map(String.init)
    }

    public static var defaultTimeoutSeconds: TimeInterval {
        guard
            let raw = ProcessInfo.processInfo.environment["AI_MACRO_CODEGEN_TIMEOUT_SECONDS"],
            let value = TimeInterval(raw)
        else {
            return 120
        }
        return value
    }
}

public struct AIMacro: BodyMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingBodyFor declaration: some DeclSyntaxProtocol & WithOptionalCodeBlockSyntax,
        in context: some MacroExpansionContext
    ) throws -> [CodeBlockItemSyntax] {
        guard let function = declaration.as(FunctionDeclSyntax.self) else {
            throw MacroExpansionErrorMessage("@ai can only be attached to a function")
        }

        let prompt = try userPrompt(from: node)
        let request = AIBodyGenerationRequest(
            userPrompt: prompt,
            functionSignature: signature(for: function),
            attachedDeclaration: declaration.trimmedDescription
        )
        let generatedBody = try AIBodyGeneratorRegistry.shared.generateBody(for: request)
        let statements: CodeBlockItemListSyntax = "\(raw: generatedBody)"
        return Array(statements)
    }

    private static func userPrompt(from node: AttributeSyntax) throws -> String {
        guard
            let arguments = node.arguments?.as(LabeledExprListSyntax.self),
            let firstArgument = arguments.first,
            let literal = firstArgument.expression.as(StringLiteralExprSyntax.self)
        else {
            throw MacroExpansionErrorMessage("@ai requires a string literal prompt")
        }

        let prompt = literal.segments.compactMap { segment -> String? in
            guard case .stringSegment(let stringSegment) = segment else {
                return nil
            }
            return stringSegment.content.text
        }.joined()

        guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw MacroExpansionErrorMessage("@ai prompt cannot be empty")
        }

        return prompt
    }

    private static func signature(for function: FunctionDeclSyntax) -> String {
        let modifiers = function.modifiers.trimmedDescription
        let modifierPrefix = modifiers.isEmpty ? "" : "\(modifiers) "
        let generics = function.genericParameterClause?.trimmedDescription ?? ""
        let whereClause = function.genericWhereClause.map { " \($0.trimmedDescription)" } ?? ""
        return "\(modifierPrefix)func \(function.name.trimmedDescription)\(generics)\(function.signature.trimmedDescription)\(whereClause)"
    }
}

private extension String {
    func removingMarkdownCodeFence() -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("```") else {
            return self
        }

        var lines = trimmed.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.count >= 2 else {
            return self
        }

        lines.removeFirst()
        if lines.last?.trimmingCharacters(in: .whitespacesAndNewlines) == "```" {
            lines.removeLast()
        }

        return lines.joined(separator: "\n")
    }
}

@main
struct AgenticSwiftPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        AIMacro.self,
    ]
}
