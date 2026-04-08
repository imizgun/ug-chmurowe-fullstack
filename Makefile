REGISTRY        = localhost:5000
BACKEND         = $(REGISTRY)/product-backend
FRONTEND        = $(REGISTRY)/product-frontend
NETWORK         = product-net
BUILDX_BUILDER  = multiarch
BUILD_DATE      = $(shell date -u +%Y-%m-%dT%H:%M:%SZ)

.PHONY: all registry build tag push clean-images pull run stop clean \
        build-v2 tag-v2 push-v2 clean-images-v2 pull-v2 run-v2 stop-v2 all-v2 \
        all-v3 buildx-setup buildx-build buildx-inspect run-v3 stop-v3 \
        all-v4 buildx-build-v4 buildx-inspect-v4 inspect-labels run-v4 stop-v4 \
        context-size-demo

# --- v1 ---

all: registry build tag push clean-images pull run

registry:
	docker run -d -p 5000:5000 --name registry --restart=always registry:2 2>/dev/null || true

build:
	docker build -t product-backend:v1 ./backend
	docker build -t product-frontend:v1 ./frontend

tag:
	docker tag product-backend:v1 $(BACKEND):v1
	docker tag product-backend:v1 $(BACKEND):latest
	docker tag product-frontend:v1 $(FRONTEND):v1
	docker tag product-frontend:v1 $(FRONTEND):latest

push:
	docker push $(BACKEND):v1
	docker push $(BACKEND):latest
	docker push $(FRONTEND):v1
	docker push $(FRONTEND):latest

clean-images:
	docker rmi product-backend:v1 product-frontend:v1 \
		$(BACKEND):v1 $(BACKEND):latest \
		$(FRONTEND):v1 $(FRONTEND):latest

pull:
	docker pull $(BACKEND):latest
	docker pull $(FRONTEND):latest

run:
	docker network create $(NETWORK) 2>/dev/null || true
	docker run -d --name product-backend \
		--network $(NETWORK) \
		--network-alias backend \
		$(BACKEND):latest
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):latest

stop:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true

clean: stop
	docker network rm $(NETWORK) 2>/dev/null || true
	docker stop registry 2>/dev/null || true
	docker rm registry 2>/dev/null || true

# --- v2: load balancing ---

all-v2: registry build-v2 tag-v2 push-v2 clean-images-v2 pull-v2 run-v2

build-v2:
	docker build -t product-frontend:v2 ./frontend

tag-v2:
	docker tag product-frontend:v2 $(FRONTEND):v2
	docker tag product-frontend:v2 $(FRONTEND):latest

push-v2:
	docker push $(FRONTEND):v2
	docker push $(FRONTEND):latest

clean-images-v2:
	docker rmi product-frontend:v2 \
		$(FRONTEND):v2 $(FRONTEND):latest

pull-v2:
	docker pull $(BACKEND):latest
	docker pull $(FRONTEND):v2

run-v2:
	docker network create $(NETWORK) 2>/dev/null || true
	docker run -d --name api-a \
		--network $(NETWORK) \
		--network-alias api-a \
		-e INSTANCE_ID=api-a \
		$(BACKEND):latest
	docker run -d --name api-b \
		--network $(NETWORK) \
		--network-alias api-b \
		-e INSTANCE_ID=api-b \
		$(BACKEND):latest
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):v2

stop-v2:
	docker stop product-frontend api-a api-b 2>/dev/null || true
	docker rm product-frontend api-a api-b 2>/dev/null || true

# --- v3: multi-platform buildx ---

all-v3: registry buildx-setup buildx-build buildx-inspect

buildx-setup:
	docker buildx create --name $(BUILDX_BUILDER) \
		--driver docker-container \
		--driver-opt network=host \
		--config buildkitd.toml \
		--use 2>/dev/null || docker buildx use $(BUILDX_BUILDER)
	docker buildx inspect --bootstrap

buildx-build:
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--tag $(BACKEND):v3 \
		--tag $(BACKEND):latest \
		--push \
		./backend
		
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--tag $(FRONTEND):v3 \
		--tag $(FRONTEND):latest \
		--push \
		./frontend

buildx-inspect:
	docker buildx imagetools inspect $(BACKEND):v3
	docker buildx imagetools inspect $(FRONTEND):v3

run-v3:
	docker network create $(NETWORK) 2>/dev/null || true
	docker run -d --name product-backend \
		--network $(NETWORK) \
		--network-alias backend \
		--network-alias api-a \
		--network-alias api-b \
		$(BACKEND):v3
		
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):v3

stop-v3:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true

# --- v4: tests + OCI labels + .dockerignore ---

all-v4: registry buildx-setup buildx-build-v4 buildx-inspect-v4

buildx-build-v4:
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag $(BACKEND):v4 \
		--tag $(BACKEND):latest \
		--push \
		./backend
		
	docker buildx build \
		--platform linux/amd64,linux/arm64 \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag $(FRONTEND):v4 \
		--tag $(FRONTEND):latest \
		--push \
		./frontend

buildx-inspect-v4:
	docker buildx imagetools inspect $(BACKEND):v4
	docker buildx imagetools inspect $(FRONTEND):v4

inspect-labels:
	docker build \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag product-backend:v4-local \
		./backend
		
	docker build \
		--build-arg BUILD_DATE=$(BUILD_DATE) \
		--build-arg VERSION=v4 \
		--build-arg NODE_ENV=production \
		--tag product-frontend:v4-local \
		./frontend
	@echo "\n--- Backend labels ---"
	docker inspect product-backend:v4-local --format='{{json .Config.Labels}}' | python3 -m json.tool
	
	@echo "\n--- Frontend labels ---"
	docker inspect product-frontend:v4-local --format='{{json .Config.Labels}}' | python3 -m json.tool

context-size-demo:
	@echo "=== WITH .dockerignore ==="
	docker build --no-cache -t context-test-with ./backend 2>&1 | grep "load build context\|transferring"
	
	@echo "\n=== WITHOUT .dockerignore (rename to disable) ==="
	mv ./backend/.dockerignore ./backend/.dockerignore.bak
	
	docker build --no-cache -t context-test-without ./backend 2>&1 | grep "load build context\|transferring"
	mv ./backend/.dockerignore.bak ./backend/.dockerignore
	docker rmi context-test-with context-test-without 2>/dev/null || true

run-v4:
	docker network create $(NETWORK) 2>/dev/null || true
	
	docker run -d --name product-backend \
		--network $(NETWORK) \
		--network-alias backend \
		--network-alias api-a \
		--network-alias api-b \
		$(BACKEND):v4
		
	docker run -d --name product-frontend \
		--network $(NETWORK) \
		-p 80:8080 \
		$(FRONTEND):v4

stop-v4:
	docker stop product-frontend product-backend 2>/dev/null || true
	docker rm product-frontend product-backend 2>/dev/null || true