#!/bin/bash
source ~/.sdkman/bin/sdkman-init.sh
sdk use java 21.0.5-tem
cd "$(dirname "$0")/backend"
./mvnw spring-boot:run
