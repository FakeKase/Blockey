import Foundation

/// Titles the app writes itself. One constant so the code that writes them and the code that
/// refuses to suggest them cannot drift apart: otherwise typing "N" suggests "New block" forever.
enum DefaultTitles {
    /// What a fresh template row is called. (The toolbar `+` that also used it was removed when
    /// Today went tap-a-gap first; the constant stays because templates still write it.)
    static let newBlock = "New block"
}
