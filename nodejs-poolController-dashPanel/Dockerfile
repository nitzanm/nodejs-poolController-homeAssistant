FROM node:22-alpine
RUN apk add --no-cache git
WORKDIR /app
RUN git clone --depth 1 https://github.com/rstrouse/nodejs-poolController-dashPanel . \
 && for f in $(find . -maxdepth 2 -name '*.json' -not -path './node_modules/*'); do \
      node -e "const fs=require('fs');const f=process.argv[1];const b=fs.readFileSync(f);if(b[0]===0xEF&&b[1]===0xBB&&b[2]===0xBF){fs.writeFileSync(f,b.subarray(3));console.log('stripped BOM:',f)}" "$f"; \
    done \
 && npm install \
 && npm run build
EXPOSE 5150
COPY run.sh /run.sh
RUN chmod +x /run.sh
ENV PERSIST_DIRS="data"
CMD ["/run.sh","node","dist/app.js"]
