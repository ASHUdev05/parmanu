#include <math.h>
#include <stdint.h>

extern double weighted(double x, int64_t n, double y, int64_t m);
extern double roundtrip(double x);
extern double products(double a, double b, double c, double d);

double scale(int64_t n, double x, int64_t m, double y)
{
	return n * x + m * y;
}

double identity(double value)
{
	return value;
}

int main(void)
{
	if (weighted(1.25, 6, -2.5, 4) != -2.0)
		return 1;
	if (weighted(0.25, INT64_C(5000000000), 1.5, -2) != 1249999997.5)
		return 2;
	if (!signbit(roundtrip(-0.0)) || signbit(roundtrip(0.0)))
		return 3;
	if (products(2.5, 3.0, 0.25, -2.0) != 8.0)
		return 4;
	return 0;
}
