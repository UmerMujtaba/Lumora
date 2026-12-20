class_name Palette
extends RefCounted
## GLOWMEND colour tokens. Matches the "Design system — tokens" board.

const MIDNIGHT := Color(0.0627, 0.1020, 0.1961)      # #101A32 app background
const VIOLET := Color(0.1608, 0.1373, 0.3098)        # #29234F panels, gradients
const CYAN := Color(0.3882, 0.9020, 0.8863)          # #63E6E2 active, magic, progress
const AQUA := Color(0.6471, 0.9529, 0.9098)          # #A5F3E8 links, secondary on dark
const GOLD := Color(1.0, 0.8275, 0.4314)             # #FFD36E primary CTA, rewards
const GOLD_LIGHT := Color(1.0, 0.8863, 0.6039)       # #FFE29A
const GOLD_DEEP := Color(0.7882, 0.5608, 0.1647)     # #C98F2A button depth
const LAVENDER := Color(0.7255, 0.6549, 1.0)         # #B9A7FF locked, notices
const CLOUD := Color(0.9608, 0.9608, 1.0)            # #F5F5FF primary text

const TEXT_2 := Color(0.7882, 0.7765, 0.9098)        # #C9C6E8 secondary text
const TEXT_3 := Color(0.6627, 0.6431, 0.8157)        # #A9A4D0 tertiary text
const ON_GOLD := Color(0.1647, 0.1216, 0.0196)       # #2A1F05 text on gold

const GLASS := Color(0.1608, 0.1373, 0.3098, 0.8)   # dark enough for white text over bright skies too
const GLASS_STRONG := Color(0.1608, 0.1373, 0.3098, 0.92)
const GLASS_BORDER := Color(0.6471, 0.9529, 0.9098, 0.22)
const DIM := Color(0.039, 0.055, 0.125, 0.65)

# World tints used by the low-poly placeholder art.
const LUMI_IVORY := Color(0.949, 0.933, 0.890)       # #F2EEE3
const LUMI_SUIT := Color(0.498, 0.651, 0.910)        # #7FA6E8
const LUMI_SUIT_DARK := Color(0.200, 0.259, 0.478)   # #33427A
const LUMI_PACK := Color(0.243, 0.310, 0.561)        # #3E4F8F
const LUMI_VISOR := Color(0.106, 0.141, 0.259)       # #1B2442


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
