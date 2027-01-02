#include <stdint.h>

extern void clear_value(int64_t *value);
extern void set_answer(int64_t *value);

/* The caller lends the integer exclusively for this call. */
void reset_value(int64_t *value)
{
	*value = 0;
}

int main(void)
{
	int64_t value = 7;

	clear_value(&value);
	if (value != 0)
		return 1;
	set_answer(&value);
	return value != 42;
}
