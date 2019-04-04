#!/bin/bash

SSH_ID_RSA_FILE="$HOME/.ssh/id_rsa"
ADMIN_API_NGINX_CONF="server {
    listen 80;
    server_name admin-api.gateway.com;
    root  /srv/app/admin-api/public;
    index index.html index.htm index.php;

    access_log /var/log/openresty/admin-api.access.log api;
    error_log /var/log/openresty/admin-api.error.log;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php$ {
        try_files \$uri /index.php =404;
        fastcgi_split_path_info ^(.+\.php)(/.+)$;
        fastcgi_pass admin-api:9000;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        include fastcgi_params;
    }

}"

ADMIN_DOCKER_FILE="FROM fpm:latest AS ADMIN-API
WORKDIR /srv/app/admin-api


FROM admin-view:latest AS ADMIN-VIEW
WORKDIR /app


FROM api-gateway:latest
COPY --from=ADMIN-API /srv/app/admin-api /srv/app/admin-api
COPY --from=ADMIN-VIEW /app/dist /srv/app/admin-api/public
RUN chmod -Rf 777 /srv/app/admin-api/storage"

ALL_DOCKER_COMPOSE_FILE="version : '3'
services:
  openresty:
    image: gateway-admin:latest
    container_name: openresty
    ports: 
      - '80:80'
    networks:
      extnetwork:
        ipv4_address: 172.22.0.4
    depends_on:
      - db
      - admin-api
    restart: always
  db:
    image: mysql:5.7.25
    restart: always
    container_name: db
    networks:
        extnetwork:
          ipv4_address: 172.22.0.2
    command:  [
      '--innodb_use_native_aio=0',
      '--explicit_defaults_for_timestamp=1',
      '--default-time-zone=+8:00',
      '--character-set-server=utf8mb4',
      '--collation-server=utf8mb4_unicode_ci'
      ]
    volumes: 
      - './db/api-gateway:/var/lib/mysql'
      - './api-gateway/deploy/mysql:/docker-entrypoint-initdb.d'
    environment:
      MYSQL_ROOT_PASSWORD: root
      MYSQL_DATABASE: apigateway
      MYSQL_USER: apigateway
      MYSQL_PASSWORD: apigateway
  admin-api:
    image: fpm:latest
    container_name: fpm
    restart: always
    extra_hosts:
        - 'api.gateway.com:172.22.0.4'
    networks:
      extnetwork:
        ipv4_address: 172.22.0.3
networks:
  extnetwork:
    ipam:
      config:
        - subnet: 172.22.0.0/16
"

funGitApiGateway(){
	git clone git@git.100tal.com:kaomanfen_open_source/api-gateway.git
	git checkout master
}

funGitAdminApi(){
	git clone git@git.100tal.com:kaomanfen_open_source/admin-api.git api-gateway/admin-api
	git checkout master
}

funGitAdminView(){
	git clone git@git.100tal.com:kaomanfen_open_source/admin-view.git api-gateway/admin-view
	git checkout master
}

funInit(){
	echo "-----------funInit-----------"
	echo "$ADMIN_API_NGINX_CONF" > api-gateway/deploy/nginx/conf/conf.d/admin-api.conf
	echo "$ALL_DOCKER_COMPOSE_FILE" > ./docker-compose.yml
  cp api-gateway/admin-api/.env.example api-gateway/admin-api/.env
}

funBuildGateway(){
	echo "-----------funBuildGateway-----------"
	docker build --rm -f "api-gateway/dockerfile" -t api-gateway:latest api-gateway
}

funBuildAdminApi(){
	echo "-----------funBuildAdminApi-----------"
	if [ ! -f "$SSH_ID_RSA_FILE" ]; then
		echo "ssh id_rsa file not found!"
		exit 0
	else
		mkdir -p api-gateway/admin-api/ssh
		cp -Rf $SSH_ID_RSA_FILE api-gateway/admin-api/ssh/id_rsa
	fi
	docker build --rm -f "api-gateway/admin-api/dockerfile" -t fpm:latest api-gateway/admin-api
}

funBuildAdminView(){
	echo "-----------funBuildAdminView-----------"
	docker build --rm -f "api-gateway/admin-view/dockerfile" -t admin-view:latest api-gateway/admin-view
}

funBuildAdmin(){
	echo "-----------funBuildAdmin-----------"
	echo "$ADMIN_DOCKER_FILE" > ./dockerfile
	docker build --rm -f "./dockerfile" -t gateway-admin:latest ./
}

funRunGateway(){
	echo "-----------funRunGateway-----------"
	docker-compose -f "api-gateway/docker-compose.yml" up -d --build
}

funRunAllGateway(){
	echo "-----------funRunAllGateway-----------"
	docker-compose -f "./docker-compose.yml" up -d --build
}
get_char()
{
  SAVEDSTTY=`stty -g`
  stty -echo
  stty cbreak
  dd if=/dev/tty bs=1 count=1 2> /dev/null
  stty -raw
  stty echo
  stty $SAVEDSTTY
}
msgGit(){
  echo -e "\n\n\n\033[32mThe project has been downloaded, please complete the configuration under the corresponding project.\033[0m\n"
  echo -e "api-gateway config file:\n\033[32mapi-gateway/config/env.lua\napi-gateway/deploy/nginx/conf/conf.d\033[0m\n\nadmin-view config file:\n\033[32mapi-gateway/admin-view/config/prod.env.js\033[0m\n\nadmin-api config file:\n\033[32mapi-gateway/admin-api/.env\n\033[0m\n\n"
  echo -e "\033[32mPress any key to next build projects...or Press Ctrl+c to cancel\033[0m"
  char=`get_char`
}
msgBuild(){
  echo -e "\n\n\n\033[32mProject images has been completed\033[0m\n"
  echo -e "\033[32mPress any key to next run projects...or Press Ctrl+c to cancel\033[0m"
  char=`get_char`
}
echo -e "\033[32m------------------------------install options-------------------------------------\033[0m"
echo "1:install all (api-gateway,admin-view,admin-api,MySQL)"
echo "2:install api-gateway (api-gateway,MySQL)"
echo -e "\033[32m-----------------------------------------------------------------------------------\033[0m\n"
read -p "Please input your select: " ch

case $ch in
	1)
	funGitApiGateway
	funGitAdminApi
	funGitAdminView
	funInit
  msgGit
	funBuildGateway
	funBuildAdminApi
	funBuildAdminView
	funBuildAdmin
  msgBuild
	funRunAllGateway
	;;
	2)
	funGitApiGateway
	funBuildGateway
	funRunGateway
	;;
esac


