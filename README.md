# AgenticSwift

AgenticSwift is a Swift macro package that provides an `@ai` body macro. Attach
the macro to a function declaration, describe the implementation you want, and
the macro asks Codex to generate Swift statements for that function body at macro
expansion time.

```swift
import AgenticSwift

@ai("Return the minimum and maximum elements in the array. If the array is empty, return nil.")
func minMax(in values: [Int]) -> (minimum: Int, maximum: Int)?
```

During compilation, the macro sends the prompt and function signature to the
configured body generator. The default generator runs `codex exec` and expects
the final answer to contain only Swift statements that belong inside the
function body.

## Package Layout

- `Sources/AgenticSwift`: Public macro API.
- `Sources/AgenticSwiftMacros`: Macro implementation, Codex CLI adapter, and the
  swappable body-generation protocol.
- `Sources/AgenticSwiftClient`: Tiny executable target that prints the usage
  shape without invoking Codex.
- `Examples/StandaloneProgram`: A standalone executable package with real
  `@ai` sample functions.
- `Tests/AgenticSwiftTests`: Macro expansion tests with a stubbed generator.

## Requirements

- Swift 6.4 or newer.
- Codex CLI available on `PATH` for the default generator.
- A local `swift-syntax` checkout at `../swift-syntax`.

The package currently uses a local SwiftPM dependency:

```swift
.package(path: "../swift-syntax")
```

Replace that with a remote `swift-syntax` dependency when publishing or using
the package outside this local checkout layout.

## Usage

Add `AgenticSwift` as a dependency and import it from the target that uses the
macro:

```swift
import AgenticSwift

@ai("Return true if the text is a palindrome. Ignore case, spaces, and punctuation.")
func isLoosePalindrome(_ text: String) -> Bool
```

The attached function should be a declaration without a manually written body.
The prompt must be a string literal.

## Running Tests

From the package root:

```bash
swift test --disable-sandbox
```

The tests do not call Codex. They replace the generator with a stub and assert
the macro expansion.

## Standalone Example

The standalone sample lives in `Examples/StandaloneProgram` and includes two
real `@ai` functions:

```swift
@ai("Return the minimum and maximum elements in the array. If the array is empty, return nil.")
func minMax(in values: [Int]) -> (minimum: Int, maximum: Int)?

@ai("Return true when the text is a palindrome. Ignore case, spaces, and punctuation.")
func isLoosePalindrome(_ text: String) -> Bool
```

Run it with:

```bash
cd Examples/StandaloneProgram
swift run --disable-sandbox
```

Building or running this example intentionally invokes Codex during macro
expansion.

## Swapping The Code Generator

The macro does not hard-code Codex into the expansion logic. Generation goes
through `AIBodyGenerating`:

```swift
public protocol AIBodyGenerating: Sendable {
    func generateBody(for request: AIBodyGenerationRequest) throws -> String
}
```

The active generator is stored in `AIBodyGeneratorRegistry.shared`. Tests use
this to install a stub generator. A future implementation can replace
`CodexCLIClient` with another local tool, service client, or deterministic code
generator without changing the public `@ai` macro.

## Codex CLI Configuration

The default `CodexCLIClient` reads these environment variables:

- `AI_MACRO_CODEGEN_EXECUTABLE`: Codex executable path or command name. Defaults
  to `codex`.
- `AI_MACRO_CODEGEN_EXTRA_ARGUMENTS`: Extra arguments appended to `codex exec`.
- `AI_MACRO_CODEGEN_TIMEOUT_SECONDS`: Generation timeout. Defaults to `120`.

The default command uses:

```bash
codex exec --skip-git-repo-check --ephemeral --sandbox read-only --ask-for-approval never
```

## License

AgenticSwift is available under the MIT License. See `LICENSE`.
