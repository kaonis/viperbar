public enum ViperVersion {
    private static let stable = "1.1.0"

    #if os(Windows)
        public static let current = "1.1.0-beta.1"
    #elseif os(Linux)
        private static let linuxPreview = "1.1.0-preview.1"
        public static let current = linuxPreview
    #else
        public static let current = stable
    #endif
}
