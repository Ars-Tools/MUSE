// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.
import PackageDescription
let package = Package(
    name: "MUSE",
	platforms: [
		.iOS(.v26),
		.tvOS(.v26),
		.macCatalyst(.v26),
        .macOS(.v26),
	],
    products: [
		.library(
			name: "MUSE.Primitives",
			targets: ["Numerics", "Dense", "Sparse", "Geometry"]
		),
        .library(
            name: "MUSE.Algorithms",
            targets: ["LinAlg", "Optimise", "Integrate"]
        ),
		.library(
			name: "MUSE.Essentials",
			targets: ["Layout", "AltVec"]
		),
		.library(
			name: "MUSE.Special",
			targets: ["Special"]
		),
    ],
	dependencies: [
		.package(url: "https://github.com/ars-tools/MUCE", branch: "release")
	],
    targets: [
		.target(
			name: "Dense",
			dependencies: ["Layout", "Numerics", "AltVec"],
			path: "Dense/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "DenseTests",
			dependencies: ["Dense"],
			path: "Dense/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
		),
		.target(
			name: "Sparse",
			dependencies: [
                "Dense",
                "AMX",
                .productItem(name: "MUCE.Auxiliary", package: "MUCE", moduleAliases: .none, condition: .none)
            ],
			path: "Sparse/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "SparseTests",
			dependencies: ["Sparse"],
			path: "Sparse/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
		),
		.target(
			name: "LinAlg",
			dependencies: ["Dense", "Sparse", "AltVec", "AMX"],
			path: "LinAlg/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "LinAlgTests",
			dependencies: ["LinAlg", "Dense", "Sparse", "Numerics"],
			path: "LinAlg/Tests",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.target(
			name: "Optimise",
			dependencies: ["Dense", "Sparse"],
			path: "Optimise/Sources",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
		),
		.testTarget(
			name: "OptimiseTests",
			dependencies: ["Optimise"],
			path: "Optimise/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
		),
        .target(
            name: "AMX",
            path: "AMX/Sources",
            publicHeadersPath: ".",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
        ),
        .testTarget(
            name: "AMXTests",
            dependencies: [
                "AMX"
            ],
            path: "AMX/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
        ),
		.target(
			name: "Numerics",
            dependencies: [
                "AMX"
            ],
			path: "Numerics/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "NumericsTests",
			dependencies: ["Numerics"],
			path: "Numerics/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
		),
        .target(
            name: "AltVec",
            dependencies: [
                "Numerics"
            ],
            path: "AltVec/Sources",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
        ),
        .testTarget(
            name: "AltVecTests",
            dependencies: ["AltVec"],
            path: "AltVec/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
        ),
		.target(
			name: "Layout",
			path: "Layout/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "LayoutTests",
			dependencies: ["Layout"],
			path: "Layout/Tests",
            cSettings: [
                .define("ACCELERATE_NEW_LAPACK"),
                .define("ACCELERATE_LAPACK_ILP64")
            ]
		),
		.target(
			name: "Geometry",
			dependencies: ["Layout", "Numerics", "Dense", "AltVec"],
			path: "Geometry/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "GeometryTests",
			dependencies: ["Geometry", "Dense", "Numerics"],
			path: "Geometry/Tests",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.target(
			name: "Integrate",
			dependencies: ["Numerics", "Dense", "Geometry", "AltVec", "AMX"],
			path: "Integrate/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "IntegrateTests",
			dependencies: ["Integrate", "Geometry", "Dense", "Numerics", "Special"],
			path: "Integrate/Tests",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.target(
			name: "Special",
			dependencies: ["Numerics", "AltVec", "AMX"],
			path: "Special/Sources",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
		.testTarget(
			name: "SpecialTests",
			dependencies: ["Special", "Numerics", "Integrate"],
			path: "Special/Tests",
			cSettings: [
				.define("ACCELERATE_NEW_LAPACK"),
				.define("ACCELERATE_LAPACK_ILP64")
			]
		),
    ]
)
