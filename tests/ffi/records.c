#include <stdint.h>

struct point {
	double x;
	double y;
};

struct reading {
	int64_t id;
	struct point position;
	int64_t count;
};

extern double translate(struct reading *reading, double dx, int64_t step);
extern int64_t copy_count(struct reading *reading, int64_t *target);

/* Only borrow the caller's record during this call. */
double observe(struct reading *reading, int64_t step)
{
	reading->position.y += 1.25;
	reading->count += step;
	return reading->position.x;
}

int main(int argc, char **argv)
{
	struct reading reading = { 77, { 1.25, 2.5 }, 9 };
	int64_t count = 0;

	(void)argv;
	if (argc > 1) {
		copy_count(&reading, &reading.count);
		return 4;
	}
	if (translate(&reading, 2.0, 5) != 7.0)
		return 1;
	if (reading.id != 77 || reading.position.x != 3.25 ||
	    reading.position.y != 3.75 || reading.count != 15)
		return 2;
	if (copy_count(&reading, &count) != 15 || count != 15)
		return 3;
	return 0;
}
