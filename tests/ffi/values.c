#include <stdint.h>

struct point {
	double x;
	double y;
};

struct sample {
	int64_t id;
	double value;
};

extern double evaluate_point(struct point point, int64_t weight,
			     struct sample sample);
extern double snapshot(struct sample *sample, struct point point);

double measure(struct sample sample, struct point point, int64_t weight)
{
	if (sample.id != INT64_C(5000000000))
		return -1;
	sample.value += point.y;
	point.x *= weight;
	return sample.value + point.x;
}

extern double combine_batch(double a, double b, double c, double d, double e,
			    double f, double g, struct point point, double tail);

double combine_samples(double a, double b, double c, double d, double e,
		       double f, double g, struct point point, double tail)
{
	return a + b + c + d + e + f + g + point.x * 2 + point.y + tail * 3;
}

int main(void)
{
	struct point point = { 2.5, 1.25 };
	struct sample sample = { INT64_C(5000000000), 4.0 };

	if (evaluate_point(point, 3, sample) != 15.25)
		return 1;
	if (snapshot(&sample, point) != 7.75 || sample.value != 4.0)
		return 2;
	if (combine_batch(1, 2, 3, 4, 5, 6, 7, point, 8) != 59.5)
		return 3;
	return 0;
}
