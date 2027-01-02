#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

/* The caller lends value exclusively for the duration of this call. */
int64_t advance_value(int64_t *value, int64_t step)
{
	*value += step;
	return *value;
}

double scale(double value)
{
	return value * 2.0;
}

int64_t report(int64_t value)
{
	if (value != 42 || puts("42") == EOF)
		exit(EXIT_FAILURE);
	return value;
}
