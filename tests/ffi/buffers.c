#include <stdint.h>

extern int64_t adjust_reading(int64_t *values, int64_t index, int64_t delta);
extern double sample_pair(double *samples, double *output, int64_t index);

/* The caller lends four elements for the duration of this call. */
int64_t total(int64_t *values)
{
	return values[0] + values[1] + values[2] + values[3];
}

int main(int argc, char **argv)
{
	int64_t values[] = { 1, 2, 3, 4 };
	double samples[] = { 1.25, 2.5, 3.75, 4.5, 5.0, 6.0 };

	if (argc > 1) {
		switch (argv[1][0]) {
		case 'n':
			adjust_reading(values, -1, 1);
			break;
		case 'u':
			sample_pair(samples, samples + 4, 4);
			break;
		case 'l':
			sample_pair(samples + 1, samples, 0);
			break;
		default:
			sample_pair(samples, samples + 3, 0);
		}
		return 4;
	}
	if (adjust_reading(values, 3, 32) != 42 || values[3] != 36)
		return 1;
	if (sample_pair(samples, samples + 4, 2) != 8.75 || samples[5] != 3.75)
		return 2;
	if (sample_pair(samples + 2, samples, 1) != 5.75 || samples[1] != 4.5)
		return 3;
	return 0;
}
