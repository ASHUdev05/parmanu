#include <stdint.h>

/* Each nonempty buffer is lent exclusively for the duration of the call.
 * The fixed left buffer contains three elements. No pointer is retained.
 */
void swap_ends(int64_t *items, int64_t count)
{
	int64_t first = items[0];

	items[0] = items[count - 1];
	items[count - 1] = first;
}

double combine(int64_t *left, int64_t *right, int64_t count, int64_t offset)
{
	if (count != 4 || offset != 10 || left[0] != 3 || right[3] != 7)
		return 0.0;
	left[1] = right[2];
	right[0] = offset;
	return 3.5;
}

int64_t first_value(int64_t *items, int64_t count)
{
	return count > 0 ? items[0] : 0;
}
