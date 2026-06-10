/// Generates a function body with Codex at macro expansion time.
///
/// The prompt should describe the implementation, while the attached function
/// signature provides the types Codex must satisfy.
///
///     @ai("return the minimum and maximum elements in the array")
///     func getMinMax(on array: [Int]) -> (Int, Int)
///
/// By default, the macro implementation runs `codex exec` and expects the final
/// answer to contain only Swift statements for the function body.
@attached(body)
public macro ai(_ prompt: String) = #externalMacro(module: "AgenticSwiftMacros", type: "AIMacro")
