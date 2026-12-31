export DOCKER_BUILDKIT := 1

.PHONY: ubuntu
ubuntu:
	docker build -t ubuntu-dots -f docker/ubuntu/Dockerfile .

.PHONY: run-ubuntu
run-ubuntu:
	docker run -it ubuntu-dots /usr/bin/zsh
