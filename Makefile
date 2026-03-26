REGISTRY   = localhost:5000
BACKEND    = $(REGISTRY)/product-backend
FRONTEND   = $(REGISTRY)/product-frontend
NETWORK    = product-net

.PHONY: all registry build tag push clean-images pull run stop clean \
        build-v2 tag-v2 push-v2 clean-images-v2 pull-v2 run-v2 stop-v2 all-v2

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
		-p 80:80 \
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
		-p 80:80 \
		$(FRONTEND):v2

stop-v2:
	docker stop product-frontend api-a api-b 2>/dev/null || true
	docker rm product-frontend api-a api-b 2>/dev/null || true
