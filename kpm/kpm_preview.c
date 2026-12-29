// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * Kernel Parameter Preview Tool (KPM)
 *
 * This module is intentionally read-only: it snapshots saved_command_line,
 * applies the test table to a private buffer, and logs the proposed result.
 * It never changes kernel command-line memory or installs a late init hook.
 */
#include <compiler.h>
#include <kpmodule.h>
#include <kallsyms.h>
#include <linux/printk.h>
#include <linux/string.h>

#define PREVIEW_LINE_MAX 4096
#define PREVIEW_TOKEN_MAX 256

KPM_NAME("kpm-parameter-preview");
KPM_VERSION("1.0.0");
KPM_LICENSE("GPL v2");
KPM_AUTHOR("said mohamed");
KPM_DESCRIPTION("Read-only kernel command-line parameter preview");

struct parameter {
    const char *key;
    const char *value;
};

/* Local test cases only; no files, configuration, or other defaults are read. */
static const struct parameter test_parameters[] = {
    { "kpm_preview", "1" },
    { "kpm_preview_mode", "local-test" },
};

static int key_matches(const char *token, unsigned int token_len,
                       const char *key)
{
    unsigned int key_len = strlen(key);

    return token_len > key_len && token[token_len - key_len - 1] == '=' &&
           !strncmp(token, key, key_len);
}

static void append_token(char *output, unsigned int *used,
                         unsigned int out_size, const char *token,
                         unsigned int token_len)
{
    unsigned int available;

    if (!token_len || *used >= out_size - 1)
        return;
    if (*used)
        output[(*used)++] = ' ';
    available = out_size - *used - 1;
    if (token_len > available)
        token_len = available;
    memcpy(output + *used, token, token_len);
    *used += token_len;
    output[*used] = '\0';
}

/* Build a proposal in private memory; never modify the source command line. */
static void make_preview(const char *source, char *output, unsigned int out_size)
{
    unsigned char found[sizeof(test_parameters) / sizeof(test_parameters[0])] = { 0 };
    unsigned int used = 0;
    const char *p = source;

    if (!out_size)
        return;
    output[0] = '\0';

    while (*p && used + 1 < out_size) {
        const char *start;
        unsigned int len, i;
        int replaced = 0;

        while (*p == ' ' || *p == '\t' || *p == '\n')
            ++p;
        if (!*p)
            break;
        start = p;
        while (*p && *p != ' ' && *p != '\t' && *p != '\n')
            ++p;
        len = (unsigned int)(p - start);

        for (i = 0; i < sizeof(test_parameters) / sizeof(test_parameters[0]); ++i) {
            if (key_matches(start, len, test_parameters[i].key)) {
                char entry[PREVIEW_TOKEN_MAX];
                unsigned int key_len = strlen(test_parameters[i].key);
                unsigned int value_len = strlen(test_parameters[i].value);
                unsigned int entry_len = key_len + 1 + value_len;

                if (!found[i]) {
                    found[i] = 1;
                    if (entry_len >= sizeof(entry))
                        entry_len = sizeof(entry) - 1;
                    memcpy(entry, test_parameters[i].key, key_len);
                    entry[key_len] = '=';
                    if (entry_len > key_len + 1)
                        memcpy(entry + key_len + 1, test_parameters[i].value,
                               entry_len - key_len - 1);
                    append_token(output, &used, out_size, entry, entry_len);
                }
                replaced = 1;
                break;
            }
        }

        if (!replaced)
            append_token(output, &used, out_size, start, len);
    }

    {
        unsigned int i;
        for (i = 0; i < sizeof(test_parameters) / sizeof(test_parameters[0]); ++i) {
            if (!found[i]) {
                char entry[PREVIEW_TOKEN_MAX];
                unsigned int key_len = strlen(test_parameters[i].key);
                unsigned int value_len = strlen(test_parameters[i].value);
                unsigned int entry_len = key_len + 1 + value_len;

                if (entry_len >= sizeof(entry))
                    entry_len = sizeof(entry) - 1;
                memcpy(entry, test_parameters[i].key, key_len);
                entry[key_len] = '=';
                if (entry_len > key_len + 1)
                    memcpy(entry + key_len + 1, test_parameters[i].value,
                           entry_len - key_len - 1);
                append_token(output, &used, out_size, entry, entry_len);
            }
        }
    }
}

static long parameter_preview_init(const char *args, const char *event,
                                   void *__user reserved)
{
    unsigned long symbol;
    const char *command_line = "";
    char preview[PREVIEW_LINE_MAX];

    (void)args;
    (void)event;
    (void)reserved;

    if (!kallsyms_lookup_name) {
        pr_info("kpm-preview: kallsyms lookup unavailable; no preview generated\n");
        return 0;
    }

    symbol = kallsyms_lookup_name("saved_command_line");
    if (symbol)
        command_line = *(const char **)symbol;
    if (!command_line)
        command_line = "";

    make_preview(command_line, preview, sizeof(preview));
    pr_info("kpm-preview: original: %.1800s\n", command_line);
    pr_info("kpm-preview: proposed (not applied): %.1800s\n", preview);
    return 0;
}

KPM_INIT(parameter_preview_init);
