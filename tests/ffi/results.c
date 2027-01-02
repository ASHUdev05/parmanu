#include <stdint.h>

struct point {
	double x;
	double y;
};

struct reading {
	int64_t id;
	double amount;
};

extern struct point swap_axes(double x, double y);
extern struct reading update_reading(struct reading *source, double delta);
extern struct reading calibrated(struct reading reading, double factor);

struct reading calibrate(struct reading reading, double factor)
{
	reading.amount *= factor;
	return reading;
}

int main(void)
{
	struct point point = swap_axes(1.25, -3.5);
	struct reading source = { INT64_C(5000000000), 2.25 };
	struct reading copy = update_reading(&source, 1.5);
	struct reading result = calibrated(copy, 2.0);

	if (point.x != -3.5 || point.y != 1.25)
		return 1;
	if (copy.id != source.id || copy.amount != 3.75 || source.amount != 3.75)
		return 2;
	if (result.id != copy.id || result.amount != 7.5)
		return 3;
	return 0;
}
