extends RefCounted
# Selected pigment and jet parameters from tavern_v2. Spouts are fractions
# of the full original corked canvas, shared with the uncorked frame.
const LIQUIDS := {
	"lemon": {
		"density": 1.04,
		"color_hex": "#F4E48E",
		"pigment_weight": 0.3,
		"alpha": 0.68
	},
	"gin": {
		"density": 0.94,
		"color_hex": "#F1F5F4",
		"pigment_weight": 0.15,
		"alpha": 0.38
	},
	"sparkling": {
		"density": 1.00,
		"color_hex": "#EFF6F7",
		"pigment_weight": 0.15,
		"alpha": 0.42
	},
	"lime": {
		"density": 1.04,
		"color_hex": "#D5E391",
		"pigment_weight": 0.31,
		"alpha": 0.65
	}
}
const JET := {
	"gravity": 2640,
	"segments": 48,
	"tiltDegrees": 108,
	"startDegrees": 85,
	"taper": 0.43,
	"gripHeight": 55,
	"wetting": 0.023,
	"swellTime": 0.042,
	"tailDelay": 0.055,
	"splash": {
		"gravity": 658,
		"launchSpeed": 204,
		"spread": 97,
		"stagger": 0.023,
		"beatImpulse": 170
	},
	"profiles": {
		"nectar": {
			"viscosity": 0.55,
			"surfaceTension": 0.72,
			"bubbleRate": 3,
			"splashStrength": 0.3,
			"speed": 86,
			"radius": 4.65,
			"rippleHz": 1.55,
			"opticalDepth": 0.31,
			"columnDepth": 0.78,
			"aeration": 0.24
		},
		"sparkling": {
			"viscosity": 0.06,
			"surfaceTension": 0.32,
			"bubbleRate": 22,
			"splashStrength": 1,
			"speed": 124,
			"radius": 4.6,
			"rippleHz": 2.2,
			"opticalDepth": 0.48,
			"columnDepth": 0.74,
			"aeration": 0.45
		},
		"water": {
			"viscosity": 0.15,
			"surfaceTension": 0.44,
			"bubbleRate": 2,
			"splashStrength": 0.67,
			"speed": 105,
			"radius": 4.45,
			"rippleHz": 1.96,
			"opticalDepth": 0.45,
			"columnDepth": 0.76,
			"aeration": 0.05
		}
	},
	"liquids": {
		"lemon": {
			"profile": "nectar",
			"pulp": 0.64
		},
		"gin": {
			"profile": "water"
		},
		"sparkling": {
			"profile": "sparkling",
			"aeration": 0.28
		}
	},
	"spouts": {
		"lemon": [
			0.5882,
			0.101259
		],
		"gin": [
			0.586831,
			0.107124
		],
		"sparkling": [
			0.690651,
			0.102541
		]
	}
}
