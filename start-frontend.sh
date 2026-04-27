#!/bin/bash
source ~/.nvm/nvm.sh
nvm use 20
cd "$(dirname "$0")/frontend"
npm start
