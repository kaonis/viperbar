public enum ViperVersion {
    private static let stable = "1.1.0"

    #if os(Windows)
        public static let current = "1.1.0-beta.1"
    #else
        public static let current = stable
    #endif
}
