#include <stdint.h>

extern int64_t adjust_last(int64_t *items, int64_t length, int64_t delta);
extern int64_t sum_three(int64_t *items);
extern int64_t combined(int64_t *left, int64_t n, int64_t *right, int64_t m);
extern double scale_item(double *data, int64_t length, int64_t index, double factor);

/* The slice stays with the caller. Read exactly length elements. */
int64_t sum_items(int64_t *items, int64_t length)
{
	int64_t sum = 0;
	int64_t i;

	for (i = 0; i < length; i++)
		sum += items[i];
	return sum;
}

int main(int argc, char **argv)
{
	int64_t values[512] = { 10, 20, 7 };
	double samples[] = { 2.5, 4.5 };

	if (argc > 1) {
		switch (argv[1][0]) {
		case 'e':
			adjust_last(values, 0, 1);
			break;
		case 'n':
			combined(values, -1, values, 0);
			break;
		case 'b':
			combined(values, INT64_MAX, values, 0);
			break;
		case 'w':
			combined((int64_t *)(UINTPTR_MAX - 7), 2, values, 0);
			break;
		case 'u':
			scale_item(samples, 2, 2, 1.0);
			break;
		case 'l':
			combined(values + 1, 2, values, 2);
			break;
		default:
			combined(values, 4, values + 3, 1);
		}
		return 9;
	}
	if (adjust_last(values, 512, 5) != 42 || values[511] != 5)
		return 1;
	if (sum_three(values) != 37)
		return 2;
	if (combined(values, 0, values, 4) != 4 ||
	    combined(values, 4, values + 2, 0) != 4 ||
	    combined(values, 2, values + 2, 3) != 5)
		return 3;
	if (scale_item(samples, 2, 1, 2.0) != 9.0 || samples[1] != 9.0)
		return 4;
	return 0;
}
