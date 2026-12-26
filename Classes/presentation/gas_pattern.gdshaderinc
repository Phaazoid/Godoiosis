// GasLook.FloorPattern, drawn: each gas's own marks per art pixel, one answer for the held-Alt floor
// (gas_floor) and the tile film (gas_film).

// 0 = plain fill, 1 = a light mark, 2 = a dark mark.
int pattern_at(int pattern, int x, int y) {
	if (pattern == 0) {
		return ((x % 8 == 2 && y % 8 == 2) || (x % 8 == 6 && y % 8 == 6)) ? 1 : 0;
	} else if (pattern == 1) {
		return (x + y) % 6 == 0 ? 2 : 0;
	} else if (pattern == 2) {
		int lx = x % 10;
		int ly = (y + ((x / 10) % 2) * 5) % 10;
		return abs(length(vec2(float(lx) - 4.5, float(ly) - 4.5)) - 2.2) < 0.55 ? 1 : 0;
	} else if (pattern == 3) {
		int lx = (x + ((y / 10) % 2) * 5) % 10;
		int ly = y % 10;
		return ((lx == 5 && ly >= 3 && ly <= 7) || (ly == 5 && lx >= 3 && lx <= 7)) ? 1 : 0;
	} else if (pattern == 4) {
		int k = x % 8;
		return y % 8 == (k < 4 ? k : 7 - k) + 2 ? 1 : 0;
	}
	return y % 7 == int(round(sin(float(x) * 0.6) * 1.4)) + 3 ? 2 : 0;
}
