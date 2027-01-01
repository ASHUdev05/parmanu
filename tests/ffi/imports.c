#include <stdint.h>

extern int64_t evaluate(int64_t n);

int64_t seed(void)
{
	return 7;
}

int64_t combine_values(int64_t a, int64_t b, int64_t c, int64_t d)
{
	return a + b * 2 + c * 3 + d * 4;
}

int main(void)
{
	if (evaluate(4) != 40)
		return 1;
	if (evaluate(-INT64_C(5000000000)) != -INT64_C(24999999980))
		return 2;
	return 0;
}
