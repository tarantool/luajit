/*
 * Testing of the write buffer.
 *
 * The write buffer accumulates the profilers' output and passes
 * it to the writer on flush. The tests below cover writing of the
 * data of all kinds, flushing on overflow, the explicit flush and
 * the error reporting.
 */

#include <errno.h>

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "lj_utils.h"
#include "lj_wbuf.h"
#include "test.h"

/* XXX: Still need normal assert for sanity checks. */
#undef NDEBUG
#include <assert.h>

/* Size of the write buffer used in the tests. */
#define BUFFER_SIZE 10

/* Size of the payload that does not fit into the write buffer. */
#define PAYLOAD_SIZE (2 * BUFFER_SIZE + 5)

/* What the writer does on flush. */
enum writer_mode {
	/* Report all the data as written. */
	WMODE_OK,
	/*
	 * Write a half of the data and then report an error:
	 * return zero, set errno and stop the stream.
	 */
	WMODE_PARTIAL,
	/*
	 * Return a short count without releasing the buffer,
	 * as a misbehaving writer would.
	 */
	WMODE_SHORT,
	/* Imitate an unrecoverable write error, e.g. ENOSPC. */
	WMODE_FAIL,
};

/* Writer context for simulating different write outcomes. */
struct writer_ctx {
	/* What the writer does on flush. */
	enum writer_mode mode;
	/* Number of performed flushes. */
	size_t flushes;
	/* Number of bytes written to out. */
	size_t written;
	/*
	 * Everything written to out, in order of writing.
	 *
	 * Must hold the bytes written over a whole test. The
	 * largest amount is produced by
	 * test_addn_pumped_through_buffer(), which writes
	 * 2 * BUFFER_SIZE bytes. 2 * PAYLOAD_SIZE is a
	 * conservative upper bound that leaves some headroom.
	 */
	uint8_t out[2 * PAYLOAD_SIZE];
};

static size_t test_writer(const void **buf_addr, size_t len, void *opt)
{
	struct writer_ctx *ctx = opt;
	const uint8_t *src = *buf_addr;
	size_t n = len;
	size_t result;
	int release = 0;

	ctx->flushes++;
	switch (ctx->mode) {
	case WMODE_FAIL:
		errno = ENOSPC;
		n = 0;
		release = 1;
		break;
	case WMODE_PARTIAL:
		/*
		 * Write a half of the data, then report an error as
		 * the writer contract requires: return zero, set
		 * errno and stop the stream by setting *buf_addr to
		 * NULL.
		 */
		errno = EIO;
		n = len / 2;
		release = 1;
		break;
	case WMODE_SHORT:
		errno = EIO;
		n = len / 2;
		break;
	case WMODE_OK:
		break;
	default:
		/* Unreachable: a test is misconfigured. */
		assert(0);
		return 0;
	}
	assert(ctx->written + n <= sizeof(ctx->out));
	memcpy(ctx->out + ctx->written, src, n);
	/* The function is called only by lj_wbuf_flush(). */
	ctx->written += n;
	if (release) {
		*buf_addr = NULL;
		result = 0;
	} else {
		result = n;
	}
	return result;
}

static void writer_ctx_init(struct writer_ctx *ctx, enum writer_mode mode)
{
	memset(ctx, 0, sizeof(*ctx));
	ctx->mode = mode;
}

/*
 * A copy of wbuf_len() from src/lj_wbuf.c: the original is a
 * static function and is not visible to the tests.
 */
static size_t wbuf_len(const struct lj_wbuf *buf)
{
	return (size_t)(buf->pos - buf->buf);
}

#define assert_wbuf_stopped_enospc(wbuf) do {				\
	assert_true(lj_wbuf_test_flag((wbuf), STREAM_STOP));		\
	assert_int_equal(lj_wbuf_errno((wbuf)), ENOSPC);		\
	assert_ptr_equal((wbuf)->buf, NULL);				\
	assert_ptr_equal((wbuf)->pos, NULL);				\
} while (0)

/*
 * Declares and initializes the objects shared by all the tests.
 * Tests that need extra local variables should declare them
 * before the macro invocation.
 */
#define WBUF_TEST_SETUP(mode)						\
	uint8_t mem[BUFFER_SIZE];					\
	struct lj_wbuf buf;						\
	struct writer_ctx ctx;						\
	writer_ctx_init(&ctx, (mode));					\
	lj_wbuf_init(&buf, test_writer, &ctx, mem, sizeof(mem))

static int test_addbyte(void *state)
{
	WBUF_TEST_SETUP(WMODE_OK);

	UNUSED(state);

	lj_wbuf_addbyte(&buf, 0x7f);
	assert_sizet_equal(wbuf_len(&buf), 1);
	assert_int_equal(mem[0], 0x7f);
	assert_sizet_equal(ctx.flushes, 0);
	assert_int_equal(lj_wbuf_errno(&buf), 0);

	return TEST_EXIT_SUCCESS;
}

static int test_addu64(void *state)
{
	WBUF_TEST_SETUP(WMODE_OK);

	UNUSED(state);

	/* 128 is encoded as two bytes. */
	lj_wbuf_addu64(&buf, 128);
	assert_sizet_equal(wbuf_len(&buf), 2);
	assert_int_equal(mem[0], 0x80);
	assert_int_equal(mem[1], 0x01);
	/*
	 * addu64() reserves LEB128_U64_MAXSIZE bytes regardless
	 * of the actual encoded length, so the buffer must be
	 * large enough to avoid a flush here.
	 */
	assert(LEB128_U64_MAXSIZE <= BUFFER_SIZE);
	assert_sizet_equal(ctx.flushes, 0);

	return TEST_EXIT_SUCCESS;
}

static int test_addn(void *state)
{
	WBUF_TEST_SETUP(WMODE_OK);

	UNUSED(state);

	lj_wbuf_addn(&buf, "xyz", 3);
	assert_sizet_equal(wbuf_len(&buf), 3);
	assert_true(memcmp(mem, "xyz", 3) == 0);
	assert_sizet_equal(ctx.flushes, 0);

	return TEST_EXIT_SUCCESS;
}

static int test_addstring(void *state)
{
	WBUF_TEST_SETUP(WMODE_OK);

	UNUSED(state);

	/* A string is a ULEB128 length followed by the payload. */
	lj_wbuf_addstring(&buf, "xyz");
	assert_sizet_equal(wbuf_len(&buf), 4);
	assert_int_equal(mem[0], 3);
	assert_true(memcmp(mem + 1, "xyz", 3) == 0);
	/*
	 * addstring() writes a ULEB128 length via addu64(), which
	 * reserves LEB128_U64_MAXSIZE bytes, so the buffer must
	 * be large enough to avoid a flush here.
	 */
	assert(LEB128_U64_MAXSIZE <= BUFFER_SIZE);
	assert_sizet_equal(ctx.flushes, 0);

	return TEST_EXIT_SUCCESS;
}

static int test_addn_pumped_through_buffer(void *state)
{
	uint8_t payload[PAYLOAD_SIZE];

	WBUF_TEST_SETUP(WMODE_OK);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	const int writes = PAYLOAD_SIZE / BUFFER_SIZE;
	/*
	 * The payload does not fit into the buffer, so it is
	 * pumped through it. Two full buffers are flushed, the
	 * rest stays in the buffer.
	 */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_sizet_equal(ctx.flushes, 2);
	assert_sizet_equal(ctx.written, 2 * BUFFER_SIZE);
	assert_true(memcmp(ctx.out, payload, 2 * BUFFER_SIZE) == 0);
	const int remains = PAYLOAD_SIZE - writes * BUFFER_SIZE;
	assert_sizet_equal(wbuf_len(&buf), remains);
	assert_true(memcmp(mem, payload + 2 * BUFFER_SIZE, remains) == 0);
	/* The implicit flushes completed without an error. */
	assert_false(lj_wbuf_test_flag(&buf, STREAM_STOP));

	return TEST_EXIT_SUCCESS;
}

static int test_addn_pumped_through_buffer_partial(void *state)
{
	uint8_t payload[PAYLOAD_SIZE];

	WBUF_TEST_SETUP(WMODE_PARTIAL);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	/*
	 * The writer writes a half of the flushed buffer and then
	 * reports an error, stopping the stream. The pumping loop
	 * stops on STREAM_STOP and does not buffer the rest of the
	 * payload.
	 */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(ctx.written, BUFFER_SIZE / 2);
	/* Not all the data has been written. */
	assert_true(ctx.written < sizeof(payload));
	assert_true(lj_wbuf_test_flag(&buf, STREAM_STOP));
	assert_int_equal(lj_wbuf_errno(&buf), EIO);
	/* The stream is stopped, so the writer released the buffer. */
	assert_ptr_equal(buf.buf, NULL);
	assert_ptr_equal(buf.pos, NULL);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_on_overflow_addbyte(void *state)
{
	uint8_t payload[BUFFER_SIZE];

	WBUF_TEST_SETUP(WMODE_OK);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	/* Fill the buffer without a flush. */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_sizet_equal(wbuf_len(&buf), sizeof(mem));

	/*
	 * A byte written to a full buffer is preceded by a flush.
	 */
	lj_wbuf_addbyte(&buf, 0xaa);
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(ctx.written, sizeof(mem));
	assert_sizet_equal(wbuf_len(&buf), 1);
	assert_int_equal(mem[0], 0xaa);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_on_overflow_addu64(void *state)
{
	uint8_t payload[BUFFER_SIZE];

	WBUF_TEST_SETUP(WMODE_OK);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	/* Fill the buffer without a flush. */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_sizet_equal(wbuf_len(&buf), sizeof(mem));

	/*
	 * An ULEB128 value written to a full buffer is preceded
	 * by a flush.
	 */
	lj_wbuf_addu64(&buf, 0);
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(ctx.written, sizeof(mem));
	assert_sizet_equal(wbuf_len(&buf), 1);
	/* 0 is encoded as a single 0x00 byte. */
	assert_int_equal(mem[0], 0x00);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_on_overflow_addn(void *state)
{
	uint8_t payload[BUFFER_SIZE];

	WBUF_TEST_SETUP(WMODE_OK);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	/* Fill the buffer without a flush. */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_sizet_equal(wbuf_len(&buf), sizeof(mem));

	/*
	 * A data block written to a full buffer is preceded by
	 * a flush.
	 */
	lj_wbuf_addn(&buf, payload, 1);
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(ctx.written, sizeof(mem));
	assert_sizet_equal(wbuf_len(&buf), 1);
	assert_int_equal(mem[0], payload[0]);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_and_write(void *state)
{
	WBUF_TEST_SETUP(WMODE_OK);

	UNUSED(state);

	lj_wbuf_addn(&buf, "xyz", 3);
	lj_wbuf_flush(&buf);
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(ctx.written, 3);
	assert_true(memcmp(ctx.out, "xyz", 3) == 0);
	/* The buffer is empty after a successful flush. */
	assert_sizet_equal(wbuf_len(&buf), 0);
	assert_false(lj_wbuf_test_flag(&buf, STREAM_STOP));
	/* The buffer is usable after the flush. */
	lj_wbuf_addbyte(&buf, 0x7f);
	assert_sizet_equal(wbuf_len(&buf), 1);
	assert_int_equal(mem[0], 0x7f);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_partial_write(void *state)
{
	WBUF_TEST_SETUP(WMODE_PARTIAL);

	UNUSED(state);

	lj_wbuf_addn(&buf, "xyz", 3);
	lj_wbuf_flush(&buf);
	/*
	 * A partial write is reported as an error: the writer writes
	 * a half, returns zero, sets errno and releases the buffer,
	 * so the stream is stopped.
	 */
	assert_true(lj_wbuf_test_flag(&buf, STREAM_STOP));
	assert_int_equal(lj_wbuf_errno(&buf), EIO);
	assert_ptr_equal(buf.buf, NULL);
	assert_ptr_equal(buf.pos, NULL);
	assert_sizet_equal(ctx.written, 1);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_short_write_without_release(void *state)
{
	WBUF_TEST_SETUP(WMODE_SHORT);

	UNUSED(state);

	lj_wbuf_addn(&buf, "xyz", 3);
	lj_wbuf_flush(&buf);
	/*
	 * A short write is treated as an error even though the writer
	 * did not release the buffer. The stream is stopped and the
	 * buffer position is reset.
	 */
	assert_true(lj_wbuf_test_flag(&buf, STREAM_STOP));
	assert_int_equal(lj_wbuf_errno(&buf), EIO);
	assert_ptr_equal(buf.buf, mem);
	assert_ptr_equal(buf.pos, mem);
	assert_sizet_equal(ctx.written, 1);
	assert_sizet_equal(wbuf_len(&buf), 0);

	/* No data is accepted after the stream is stopped. */
	lj_wbuf_addn(&buf, "abc", 3);
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(wbuf_len(&buf), 0);

	return TEST_EXIT_SUCCESS;
}

static int test_flush_stopped_stream(void *state)
{
	WBUF_TEST_SETUP(WMODE_FAIL);

	UNUSED(state);

	lj_wbuf_addn(&buf, "xyz", 3);
	lj_wbuf_flush(&buf);
	assert_wbuf_stopped_enospc(&buf);
	assert_sizet_equal(ctx.flushes, 1);

	/* A stopped stream is not flushed again. */
	lj_wbuf_flush(&buf);
	assert_sizet_equal(ctx.flushes, 1);

	return TEST_EXIT_SUCCESS;
}

static int test_write_to_stopped_stream(void *state)
{
	WBUF_TEST_SETUP(WMODE_FAIL);

	UNUSED(state);

	lj_wbuf_addn(&buf, "xyz", 3);
	lj_wbuf_flush(&buf);
	assert_wbuf_stopped_enospc(&buf);

	/* Writes to a stopped stream are ignored. */
	lj_wbuf_addbyte(&buf, 0x7f);
	lj_wbuf_addu64(&buf, 128);
	lj_wbuf_addn(&buf, "xyz", 3);
	lj_wbuf_addstring(&buf, "xyz");
	assert_wbuf_stopped_enospc(&buf);
	assert_sizet_equal(ctx.flushes, 1);
	assert_sizet_equal(ctx.written, 0);

	return TEST_EXIT_SUCCESS;
}

static int test_terminate(void *state)
{
	WBUF_TEST_SETUP(WMODE_OK);

	UNUSED(state);

	buf.saved_errno = EIO;
	buf.flags = STREAM_STOP;
	lj_wbuf_terminate(&buf);
	assert_true(buf.writer == NULL);
	assert_ptr_equal(buf.ctx, NULL);
	assert_ptr_equal(buf.buf, NULL);
	assert_ptr_equal(buf.pos, NULL);
	assert_sizet_equal(buf.size, 0);
	assert_int_equal(buf.flags, 0);
	assert_int_equal(lj_wbuf_errno(&buf), 0);

	return TEST_EXIT_SUCCESS;
}

/*
 * A writer may release the buffer and set *data to NULL on an
 * unrecoverable error (e.g. ENOSPC). The stream is stopped in
 * this case, so the write functions must not touch the released
 * buffer.
 */
static int test_addbyte_failed_flush(void *state)
{
	size_t i;

	WBUF_TEST_SETUP(WMODE_FAIL);
	UNUSED(state);

	/* Fill the buffer without flushes. */
	for (i = 0; i < sizeof(mem); ++i)
		lj_wbuf_addbyte(&buf, (uint8_t)i);
	assert_sizet_equal(ctx.flushes, 0);
	assert_sizet_equal(wbuf_len(&buf), sizeof(mem));

	/*
	 * The buffer is full, so the byte below triggers a failed
	 * flush.
	 */
	lj_wbuf_addbyte(&buf, 0xaa);
	assert_wbuf_stopped_enospc(&buf);
	assert_sizet_equal(ctx.flushes, 1);

	return TEST_EXIT_SUCCESS;
}

static int test_addu64_failed_flush(void *state)
{
	WBUF_TEST_SETUP(WMODE_FAIL);

	UNUSED(state);

	/* The maximal value takes exactly BUFFER_SIZE bytes. */
	lj_wbuf_addu64(&buf, UINT64_MAX);
	assert_sizet_equal(wbuf_len(&buf), sizeof(mem));

	/*
	 * There is no space left, so the next write triggers
	 * a failed flush.
	 */
	lj_wbuf_addu64(&buf, 0);
	assert_wbuf_stopped_enospc(&buf);
	assert_sizet_equal(ctx.flushes, 1);

	return TEST_EXIT_SUCCESS;
}

static int test_addn_failed_flush(void *state)
{
	uint8_t payload[BUFFER_SIZE];

	WBUF_TEST_SETUP(WMODE_FAIL);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	/* Fill the buffer without flushes. */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_sizet_equal(ctx.flushes, 0);

	/*
	 * There is no space left, so the next write triggers
	 * a failed flush.
	 */
	lj_wbuf_addn(&buf, "b", 1);
	assert_wbuf_stopped_enospc(&buf);
	assert_sizet_equal(ctx.flushes, 1);

	return TEST_EXIT_SUCCESS;
}

static int test_addn_failed_flush_in_loop(void *state)
{
	uint8_t payload[PAYLOAD_SIZE];

	WBUF_TEST_SETUP(WMODE_FAIL);
	UNUSED(state);
	memset(payload, 'a', sizeof(payload));

	/*
	 * The payload does not fit into the buffer, so it is
	 * pumped through it. The flush fails in the middle of the
	 * pump loop.
	 */
	lj_wbuf_addn(&buf, payload, sizeof(payload));
	assert_wbuf_stopped_enospc(&buf);
	assert_sizet_equal(ctx.flushes, 1);

	return TEST_EXIT_SUCCESS;
}

int main(void)
{
	const struct test_unit tgroup[] = {
		test_unit_def(test_addbyte),
		test_unit_def(test_addu64),
		test_unit_def(test_addn),
		test_unit_def(test_addstring),
		test_unit_def(test_addn_pumped_through_buffer),
		test_unit_def(test_addn_pumped_through_buffer_partial),
		test_unit_def(test_flush_on_overflow_addbyte),
		test_unit_def(test_flush_on_overflow_addu64),
		test_unit_def(test_flush_on_overflow_addn),
		test_unit_def(test_flush_and_write),
		test_unit_def(test_flush_partial_write),
		test_unit_def(test_flush_short_write_without_release),
		test_unit_def(test_flush_stopped_stream),
		test_unit_def(test_write_to_stopped_stream),
		test_unit_def(test_terminate),
		test_unit_def(test_addbyte_failed_flush),
		test_unit_def(test_addu64_failed_flush),
		test_unit_def(test_addn_failed_flush),
		test_unit_def(test_addn_failed_flush_in_loop),
	};
	const int test_result = test_run_group(tgroup, NULL);

	return test_result;
}
