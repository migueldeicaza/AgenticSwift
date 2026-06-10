import AgenticSwift

@ai("Return the minimum and maximum elements in the array. If the array is empty, return nil.")
func minMax(in values: [Int]) -> (minimum: Int, maximum: Int)?

@ai("Return true when the text is a palindrome. Ignore case, spaces, and punctuation.")
func isLoosePalindrome(_ text: String) -> Bool

let readings = [12, -4, 27, 9, 27, 3]

if let bounds = minMax(in: readings) {
    print("Minimum: \(bounds.minimum)")
    print("Maximum: \(bounds.maximum)")
} else {
    print("No readings")
}

let phrase = "Never odd or even"
print("\"\(phrase)\" palindrome: \(isLoosePalindrome(phrase))")
