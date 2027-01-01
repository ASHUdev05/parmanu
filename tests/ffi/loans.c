#include <stdint.h>

extern int64_t record_payment(int64_t *count, double payment, double *amount,
			      int64_t step);

/* Both pointers are exclusive and valid only during this call. */
int64_t adjust(int64_t step, double *amount, int64_t *count)
{
	*amount *= 2.0;
	*count += step;
	return *count;
}

int main(int argc, char **argv)
{
	int64_t count = 5;
	double amount = 1.5;
	unsigned char buffer[24];

	if (argc > 1) {
		if (argv[1][0] == 'n')
			record_payment(0, 1.0, &amount, 1);
		else if (argv[1][0] == 'a')
			record_payment(&count, 1.0, (double *)&count, 1);
		else {
			uintptr_t address = (uintptr_t)buffer | 1;

			record_payment((int64_t *)address, 1.0, &amount, 1);
		}
		return 3;
	}
	if (record_payment(&count, 2.25, &amount, 4) != 20)
		return 1;
	if (count != 10 || amount != 7.5)
		return 2;
	return 0;
}
