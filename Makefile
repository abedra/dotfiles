export DOCKER_BUILDKIT := 1

.PHONY: ubuntu
ubuntu:
	docker build -t ubuntu-dots -f docker/ubuntu/Dockerfile .

.PHONY: run-ubuntu
run-ubuntu:
	docker run -it ubuntu-dots /usr/bin/zsh

SHELL_SCRIPTS := install.sh functions.sh tests/*.sh

.PHONY: lint
lint:
	for script in $(SHELL_SCRIPTS); do bash -n "$$script" || exit 1; done
	shellcheck -x $(SHELL_SCRIPTS)
	bash tests/check_config.sh

.PHONY: test
test:
	bash tests/install_test.sh

.PHONY: check
check: lint test
