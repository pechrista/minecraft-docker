ARG ENDSTONE_VERSION=0.11.18
FROM endstone/endstone:${ENDSTONE_VERSION}

ARG ESSENTIALS_COMMIT=0f101dd0eebd1a1a379e8dbc61e6082b1c048c21

RUN mkdir -p /tmp/essentials-src /opt/endstone-plugins \
    && python -c "import urllib.request; urllib.request.urlretrieve('https://github.com/MakiTazo/Essentials-MakiTazo/archive/${ESSENTIALS_COMMIT}.tar.gz', '/tmp/essentials.tar.gz')" \
    && tar -xzf /tmp/essentials.tar.gz --strip-components=1 -C /tmp/essentials-src \
    && rm \
        /tmp/essentials-src/src/endstone_essmakitazo/commands/endersee.py \
        /tmp/essentials-src/src/endstone_essmakitazo/commands/invsee.py \
    && pip wheel \
        --no-deps \
        --wheel-dir /opt/endstone-plugins \
        /tmp/essentials-src \
    && rm -rf /tmp/essentials-src /tmp/essentials.tar.gz

WORKDIR /bedrock
VOLUME ["/bedrock"]
EXPOSE 19132/tcp 19132/udp

COPY entrypoint.sh /usr/local/bin/minecraft-entrypoint.sh
RUN chmod +x /usr/local/bin/minecraft-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/minecraft-entrypoint.sh"]
