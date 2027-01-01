#include <stdint.h>

extern double batch(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e,
		    int64_t f, int64_t g, int64_t h, int64_t i, int64_t j,
		    double x, double y, double z, double u, double v, double w);

extern double difference(double a, double b, double c, double d, double e,
			 double f, double g, double h, double i, double j,
			 int64_t sign);

double delta(double a, double b, double c, double d, double e,
	     double f, double g, double h, double i, int64_t sign, double j)
{
	if (b != 9 || c != 8 || d != 7 || e != 6 ||
	    f != 5 || g != 4 || h != 3 || i != 2)
		return 0;
	return sign * (a - j);
}

int64_t adjust(int64_t value)
{
	return value + 100;
}

double score(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e,
	     int64_t f, int64_t g, int64_t h, int64_t i, double x,
	     int64_t j, double y, double z, double u, double v, double w)
{
	if (a != INT64_C(5000000001) || b != 9 || c != 8 || d != 7 ||
	    e != 6 || f != 5 || g != 4 || h != 3 || i != 2 || j != 101)
		return -1;
	if (x != 6.5 || y != 5.5 || z != 4.5 || u != 3.5 || v != 2.5)
		return -2;
	return w;
}

int main(void)
{
	double result = batch(1, 2, 3, 4, 5, 6, 7, 8, 9, INT64_C(5000000000),
			      1.5, 2.5, 3.5, 4.5, 5.5, 6.5);

	if (result != 1.5)
		return 1;
	if (difference(1.25, 2, 3, 4, 5, 6, 7, 8, 9, 10.75, -1) != -9.5)
		return 2;
	return 0;
}
