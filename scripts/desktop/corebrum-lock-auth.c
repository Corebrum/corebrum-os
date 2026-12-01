/* Setuid-root PAM check for gtklock. Verifies only getuid()'s password.
   greetd runs PAM as root; gtklock runs as the session user. On some images
   unix_chkpwd cannot verify the caller's password, so gtklock cannot unlock. */
#define _GNU_SOURCE

#include <errno.h>
#include <pwd.h>
#include <security/pam_appl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define COREBRUM_LOCK_AUTH_MAX 512

typedef struct {
	const char *pw;
} conv_data;

static int conv(int num_msg, const struct pam_message **msg, struct pam_response **resp, void *appdata) {
	conv_data *data = appdata;
	size_t i;

	*resp = calloc((size_t)num_msg, sizeof(struct pam_response));
	if (*resp == NULL)
		return PAM_BUF_ERR;

	for (i = 0; i < (size_t)num_msg; i++) {
		(*resp)[i].resp_retcode = PAM_SUCCESS;
		if (msg[i]->msg_style == PAM_PROMPT_ECHO_OFF || msg[i]->msg_style == PAM_PROMPT_ECHO_ON) {
			if (data->pw == NULL)
				return PAM_CONV_ERR;
			(*resp)[i].resp = strdup(data->pw);
			if ((*resp)[i].resp == NULL)
				return PAM_BUF_ERR;
		}
	}
	return PAM_SUCCESS;
}

static ssize_t read_password(char *buf, size_t maxlen) {
	size_t len = 0;

	if (maxlen < 2)
		return -1;

	while (len + 1 < maxlen) {
		ssize_t n = read(STDIN_FILENO, buf + len, 1);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			return -1;
		}
		if (n == 0)
			break;
		len++;
		if (buf[len - 1] == '\n') {
			buf[len - 1] = '\0';
			return (ssize_t)(len - 1);
		}
	}
	if (len == maxlen - 1) {
		buf[len] = '\0';
		return (ssize_t)len;
	}
	buf[len] = '\0';
	return (ssize_t)len;
}

int main(void) {
	uid_t ruid;
	struct passwd *pwd;
	char pw[COREBRUM_LOCK_AUTH_MAX];
	ssize_t pw_len;
	struct pam_handle *handle = NULL;
	struct pam_conv pamc;
	conv_data data;
	int pam_status;
	int ret;

	ruid = getuid();
	errno = 0;
	pwd = getpwuid(ruid);
	if (pwd == NULL)
		return 2;

	pw_len = read_password(pw, sizeof(pw));
	if (pw_len < 0)
		return 3;

	data.pw = pw;
	pamc.conv = conv;
	pamc.appdata_ptr = &data;

	pam_status = pam_start("gtklock", pwd->pw_name, &pamc, &handle);
	if (pam_status != PAM_SUCCESS)
		return 10 + pam_status;

	ret = pam_authenticate(handle, 0);
	if (ret == PAM_SUCCESS)
		pam_setcred(handle, PAM_REFRESH_CRED);
	pam_end(handle, ret);

	memset(pw, 0, sizeof(pw));
	return ret == PAM_SUCCESS ? 0 : 1;
}