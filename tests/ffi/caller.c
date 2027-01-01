#include <stdint.h>

extern int64_t answer(void);
extern int64_t parmanu_mix(int64_t a, int64_t b, int64_t c, int64_t d);

int main(void)
{
	if (answer() != 42)
		return 1;
	if (parmanu_mix(7, -13, 5, 3) != -32)
		return 2;
	if (parmanu_mix(INT64_C(5000000000), 3, 1, 2) != INT64_C(7499999999))
		return 3;
	return 0;
}
