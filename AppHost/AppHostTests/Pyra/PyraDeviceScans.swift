@testable import AppHost

/// Mẫu màu THẬT các lần quét Pyraminx carbon trên BonGao (app.log, 2026-11-29, giờ UTC) — thứ tự facelet.
enum PyraDeviceScans {
    static let scan1339: [CubeRGB] = [
        CubeRGB(r: 0.973, g: 0.878, b: 0.209), CubeRGB(r: 0.759, g: 0.111, b: 0.117), CubeRGB(r: 0.956, g: 0.858, b: 0.088),
        CubeRGB(r: 0.309, g: 0.840, b: 0.272), CubeRGB(r: 0.752, g: 0.091, b: 0.125), CubeRGB(r: 0.756, g: 0.137, b: 0.138),
        CubeRGB(r: 0.280, g: 0.834, b: 0.264), CubeRGB(r: 0.976, g: 0.890, b: 0.044), CubeRGB(r: 0.434, g: 0.512, b: 0.296),
        CubeRGB(r: 0.841, g: 0.126, b: 0.187), CubeRGB(r: 0.810, g: 0.159, b: 0.183), CubeRGB(r: 0.741, g: 0.095, b: 0.138),
        CubeRGB(r: 0.961, g: 0.845, b: 0.070), CubeRGB(r: 0.990, g: 0.912, b: 0.028), CubeRGB(r: 0.339, g: 0.860, b: 0.348),
        CubeRGB(r: 0.690, g: 0.224, b: 0.136), CubeRGB(r: 0.821, g: 0.107, b: 0.126), CubeRGB(r: 0.644, g: 0.049, b: 0.080),
        CubeRGB(r: 0.163, g: 0.508, b: 0.815), CubeRGB(r: 0.049, g: 0.443, b: 0.748), CubeRGB(r: 0.073, g: 0.426, b: 0.709),
        CubeRGB(r: 0.046, g: 0.422, b: 0.712), CubeRGB(r: 0.279, g: 0.887, b: 0.346), CubeRGB(r: 0.277, g: 0.893, b: 0.333),
        CubeRGB(r: 0.272, g: 0.882, b: 0.321), CubeRGB(r: 0.320, g: 0.891, b: 0.390), CubeRGB(r: 0.247, g: 0.833, b: 0.294),
        CubeRGB(r: 0.978, g: 0.888, b: 0.130), CubeRGB(r: 0.960, g: 0.884, b: 0.130), CubeRGB(r: 0.979, g: 0.887, b: 0.134),
        CubeRGB(r: 0.289, g: 0.581, b: 0.816), CubeRGB(r: 0.287, g: 0.885, b: 0.351), CubeRGB(r: 0.082, g: 0.446, b: 0.710),
        CubeRGB(r: 0.952, g: 0.896, b: 0.255), CubeRGB(r: 0.528, g: 0.674, b: 0.603), CubeRGB(r: 0.215, g: 0.517, b: 0.785),
    ]
    static let scan1340: [CubeRGB] = [
        CubeRGB(r: 0.205, g: 0.540, b: 0.870), CubeRGB(r: 0.517, g: 0.667, b: 0.582), CubeRGB(r: 0.150, g: 0.472, b: 0.777),
        CubeRGB(r: 0.982, g: 0.911, b: 0.212), CubeRGB(r: 0.968, g: 0.856, b: 0.157), CubeRGB(r: 0.976, g: 0.872, b: 0.137),
        CubeRGB(r: 0.971, g: 0.885, b: 0.189), CubeRGB(r: 0.070, g: 0.483, b: 0.632), CubeRGB(r: 0.294, g: 0.896, b: 0.373),
        CubeRGB(r: 0.880, g: 0.223, b: 0.297), CubeRGB(r: 0.380, g: 0.881, b: 0.358), CubeRGB(r: 0.826, g: 0.175, b: 0.215),
        CubeRGB(r: 0.846, g: 0.269, b: 0.189), CubeRGB(r: 0.141, g: 0.468, b: 0.654), CubeRGB(r: 0.977, g: 0.891, b: 0.158),
        CubeRGB(r: 0.314, g: 0.880, b: 0.333), CubeRGB(r: 0.963, g: 0.881, b: 0.145), CubeRGB(r: 0.994, g: 0.896, b: 0.133),
        CubeRGB(r: 0.440, g: 0.937, b: 0.518), CubeRGB(r: 0.108, g: 0.483, b: 0.804), CubeRGB(r: 0.311, g: 0.851, b: 0.419),
        CubeRGB(r: 0.318, g: 0.927, b: 0.405), CubeRGB(r: 0.019, g: 0.438, b: 0.771), CubeRGB(r: 0.043, g: 0.422, b: 0.721),
        CubeRGB(r: 0.023, g: 0.442, b: 0.785), CubeRGB(r: 0.291, g: 0.855, b: 0.387), CubeRGB(r: 0.269, g: 0.854, b: 0.356),
        CubeRGB(r: 0.727, g: 0.283, b: 0.330), CubeRGB(r: 0.609, g: 0.537, b: 0.303), CubeRGB(r: 0.939, g: 0.417, b: 0.245),
        CubeRGB(r: 0.873, g: 0.404, b: 0.331), CubeRGB(r: 0.986, g: 0.891, b: 0.120), CubeRGB(r: 0.377, g: 0.879, b: 0.333),
        CubeRGB(r: 0.864, g: 0.138, b: 0.159), CubeRGB(r: 0.929, g: 0.187, b: 0.257), CubeRGB(r: 0.929, g: 0.144, b: 0.218),
    ]
    static let scan1352: [CubeRGB] = [
        CubeRGB(r: 0.977, g: 0.462, b: 0.253), CubeRGB(r: 0.925, g: 0.239, b: 0.218), CubeRGB(r: 0.990, g: 0.863, b: 0.233),
        CubeRGB(r: 0.901, g: 0.192, b: 0.252), CubeRGB(r: 0.822, g: 0.128, b: 0.192), CubeRGB(r: 0.835, g: 0.163, b: 0.192),
        CubeRGB(r: 0.976, g: 0.841, b: 0.138), CubeRGB(r: 0.831, g: 0.130, b: 0.168), CubeRGB(r: 0.767, g: 0.150, b: 0.206),
        CubeRGB(r: 0.977, g: 0.894, b: 0.177), CubeRGB(r: 0.319, g: 0.868, b: 0.358), CubeRGB(r: 0.330, g: 0.857, b: 0.347),
        CubeRGB(r: 0.978, g: 0.897, b: 0.169), CubeRGB(r: 0.982, g: 0.851, b: 0.137), CubeRGB(r: 0.958, g: 0.843, b: 0.162),
        CubeRGB(r: 0.758, g: 0.137, b: 0.150), CubeRGB(r: 0.984, g: 0.858, b: 0.128), CubeRGB(r: 0.931, g: 0.858, b: 0.232),
        CubeRGB(r: 0.413, g: 0.930, b: 0.457), CubeRGB(r: 0.346, g: 0.930, b: 0.392), CubeRGB(r: 0.911, g: 0.276, b: 0.319),
        CubeRGB(r: 0.988, g: 0.877, b: 0.229), CubeRGB(r: 0.309, g: 0.903, b: 0.352), CubeRGB(r: 0.344, g: 0.914, b: 0.409),
        CubeRGB(r: 0.280, g: 0.860, b: 0.330), CubeRGB(r: 0.335, g: 0.899, b: 0.369), CubeRGB(r: 0.263, g: 0.827, b: 0.326),
        CubeRGB(r: 0.251, g: 0.589, b: 0.845), CubeRGB(r: 0.102, g: 0.507, b: 0.842), CubeRGB(r: 0.190, g: 0.498, b: 0.766),
        CubeRGB(r: 0.190, g: 0.568, b: 0.911), CubeRGB(r: 0.432, g: 0.535, b: 0.627), CubeRGB(r: 0.115, g: 0.426, b: 0.693),
        CubeRGB(r: 0.105, g: 0.521, b: 0.883), CubeRGB(r: 0.296, g: 0.533, b: 0.789), CubeRGB(r: 0.288, g: 0.562, b: 0.850),
    ]
    static let scan1354Dark: [CubeRGB] = [
        CubeRGB(r: 0.575, g: 0.184, b: 0.107), CubeRGB(r: 0.236, g: 0.115, b: 0.118), CubeRGB(r: 0.072, g: 0.046, b: 0.038),
        CubeRGB(r: 0.055, g: 0.035, b: 0.048), CubeRGB(r: 0.909, g: 0.741, b: 0.117), CubeRGB(r: 0.138, g: 0.127, b: 0.089),
        CubeRGB(r: 0.032, g: 0.066, b: 0.058), CubeRGB(r: 0.021, g: 0.043, b: 0.069), CubeRGB(r: 0.034, g: 0.201, b: 0.344),
        CubeRGB(r: 0.474, g: 0.426, b: 0.183), CubeRGB(r: 0.042, g: 0.089, b: 0.066), CubeRGB(r: 0.015, g: 0.049, b: 0.019),
        CubeRGB(r: 0.054, g: 0.035, b: 0.034), CubeRGB(r: 0.031, g: 0.087, b: 0.074), CubeRGB(r: 0.016, g: 0.058, b: 0.024),
        CubeRGB(r: 0.070, g: 0.087, b: 0.077), CubeRGB(r: 0.053, g: 0.032, b: 0.026), CubeRGB(r: 0.377, g: 0.112, b: 0.142),
        CubeRGB(r: 0.028, g: 0.068, b: 0.066), CubeRGB(r: 0.095, g: 0.172, b: 0.254), CubeRGB(r: 0.022, g: 0.029, b: 0.029),
        CubeRGB(r: 0.150, g: 0.142, b: 0.084), CubeRGB(r: 0.828, g: 0.668, b: 0.114), CubeRGB(r: 0.141, g: 0.130, b: 0.054),
        CubeRGB(r: 0.052, g: 0.059, b: 0.048), CubeRGB(r: 0.033, g: 0.055, b: 0.073), CubeRGB(r: 0.051, g: 0.103, b: 0.153),
        CubeRGB(r: 0.049, g: 0.055, b: 0.096), CubeRGB(r: 0.075, g: 0.153, b: 0.107), CubeRGB(r: 0.040, g: 0.118, b: 0.200),
        CubeRGB(r: 0.067, g: 0.151, b: 0.228), CubeRGB(r: 0.095, g: 0.091, b: 0.109), CubeRGB(r: 0.199, g: 0.067, b: 0.083),
        CubeRGB(r: 0.050, g: 0.076, b: 0.104), CubeRGB(r: 0.156, g: 0.479, b: 0.298), CubeRGB(r: 0.208, g: 0.606, b: 0.266),
    ]
    static let scan1356: [CubeRGB] = [
        CubeRGB(r: 0.894, g: 0.855, b: 0.208), CubeRGB(r: 0.217, g: 0.780, b: 0.298), CubeRGB(r: 0.225, g: 0.749, b: 0.295),
        CubeRGB(r: 0.761, g: 0.123, b: 0.180), CubeRGB(r: 0.215, g: 0.720, b: 0.280), CubeRGB(r: 0.327, g: 0.804, b: 0.286),
        CubeRGB(r: 0.870, g: 0.594, b: 0.158), CubeRGB(r: 0.765, g: 0.093, b: 0.172), CubeRGB(r: 0.895, g: 0.166, b: 0.224),
        CubeRGB(r: 0.337, g: 0.899, b: 0.392), CubeRGB(r: 0.041, g: 0.453, b: 0.811), CubeRGB(r: 0.868, g: 0.067, b: 0.169),
        CubeRGB(r: 0.986, g: 0.847, b: 0.174), CubeRGB(r: 0.997, g: 0.858, b: 0.135), CubeRGB(r: 0.985, g: 0.852, b: 0.157),
        CubeRGB(r: 0.982, g: 0.851, b: 0.148), CubeRGB(r: 0.035, g: 0.429, b: 0.765), CubeRGB(r: 0.013, g: 0.420, b: 0.769),
        CubeRGB(r: 0.980, g: 0.107, b: 0.220), CubeRGB(r: 0.900, g: 0.573, b: 0.206), CubeRGB(r: 0.995, g: 0.876, b: 0.221),
        CubeRGB(r: 0.927, g: 0.110, b: 0.200), CubeRGB(r: 0.743, g: 0.610, b: 0.186), CubeRGB(r: 0.758, g: 0.839, b: 0.230),
        CubeRGB(r: 0.120, g: 0.528, b: 0.565), CubeRGB(r: 0.313, g: 0.357, b: 0.622), CubeRGB(r: 0.038, g: 0.463, b: 0.794),
        CubeRGB(r: 0.253, g: 0.705, b: 0.408), CubeRGB(r: 0.039, g: 0.496, b: 0.834), CubeRGB(r: 0.198, g: 0.660, b: 0.621),
        CubeRGB(r: 0.764, g: 0.196, b: 0.325), CubeRGB(r: 0.060, g: 0.463, b: 0.815), CubeRGB(r: 0.246, g: 0.711, b: 0.496),
        CubeRGB(r: 0.365, g: 0.893, b: 0.374), CubeRGB(r: 0.975, g: 0.097, b: 0.224), CubeRGB(r: 0.924, g: 0.133, b: 0.233),
    ]
    static let scan1400: [CubeRGB] = [
        CubeRGB(r: 0.663, g: 0.436, b: 0.411), CubeRGB(r: 0.732, g: 0.727, b: 0.376), CubeRGB(r: 0.891, g: 0.238, b: 0.226),
        CubeRGB(r: 0.559, g: 0.656, b: 0.493), CubeRGB(r: 0.784, g: 0.728, b: 0.374), CubeRGB(r: 0.989, g: 0.868, b: 0.091),
        CubeRGB(r: 0.867, g: 0.789, b: 0.285), CubeRGB(r: 0.717, g: 0.763, b: 0.371), CubeRGB(r: 0.056, g: 0.479, b: 0.799),
        CubeRGB(r: 0.968, g: 0.254, b: 0.337), CubeRGB(r: 0.944, g: 0.643, b: 0.280), CubeRGB(r: 0.973, g: 0.483, b: 0.175),
        CubeRGB(r: 0.969, g: 0.477, b: 0.199), CubeRGB(r: 0.902, g: 0.683, b: 0.148), CubeRGB(r: 0.824, g: 0.514, b: 0.182),
        CubeRGB(r: 0.442, g: 0.802, b: 0.321), CubeRGB(r: 0.434, g: 0.298, b: 0.434), CubeRGB(r: 0.102, g: 0.527, b: 0.841),
        CubeRGB(r: 0.756, g: 0.912, b: 0.224), CubeRGB(r: 0.308, g: 0.935, b: 0.371), CubeRGB(r: 0.712, g: 0.332, b: 0.246),
        CubeRGB(r: 0.928, g: 0.109, b: 0.187), CubeRGB(r: 0.282, g: 0.911, b: 0.345), CubeRGB(r: 0.859, g: 0.888, b: 0.180),
        CubeRGB(r: 0.966, g: 0.518, b: 0.146), CubeRGB(r: 0.866, g: 0.102, b: 0.176), CubeRGB(r: 0.796, g: 0.502, b: 0.447),
        CubeRGB(r: 0.917, g: 0.249, b: 0.335), CubeRGB(r: 0.215, g: 0.688, b: 0.788), CubeRGB(r: 0.807, g: 0.281, b: 0.419),
        CubeRGB(r: 0.364, g: 0.964, b: 0.438), CubeRGB(r: 0.421, g: 0.928, b: 0.484), CubeRGB(r: 0.421, g: 0.896, b: 0.503),
        CubeRGB(r: 0.180, g: 0.601, b: 0.948), CubeRGB(r: 0.163, g: 0.592, b: 0.954), CubeRGB(r: 0.122, g: 0.387, b: 0.620),
    ]
    /// Các lần quét đủ màu (lần 13:54 gần như toàn đen — lỗi lấy mẫu, xét riêng).
    static let colored = [scan1339, scan1340, scan1352, scan1356, scan1400]
}
