/// Evaluates the backdrop's row-major RGBA matrix on an opaque grey pixel, clamping only the output.
struct BackdropMatrix {
    let values: [Float]

    func rgb(forGrey grey: Float) -> SIMD3<Float> {
        SIMD3(channel(at: 0, grey: grey), channel(at: 5, grey: grey), channel(at: 10, grey: grey))
    }

    private func channel(at index: Int, grey: Float) -> Float {
        let value =
            values[index] * grey + values[index + 1] * grey + values[index + 2] * grey
            + values[index + 3] + values[index + 4]
        return min(max(value, 0), 1)
    }
}
