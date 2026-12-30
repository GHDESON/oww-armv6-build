# Raspbian Wheezy provides the ARMv6 + VFP hard-float userspace.
# Debian's official Wheezy armhf binaries target ARMv7 and are not suitable.
FROM --platform=linux/arm/v6 trapexit/raspbian:wheezy-armhf

ENV DEBIAN_FRONTEND=noninteractive
RUN printf '%s\n' \
    'deb [trusted=yes] http://legacy.raspbian.org/raspbian wheezy main contrib non-free rpi' \
    > /etc/apt/sources.list \
 && apt-get -o Acquire::Check-Valid-Until=false update \
 && apt-get install -y --no-install-recommends \
      build-essential make ca-certificates file binutils \
      libcurl4-openssl-dev pkg-config intltool \
 && rm -rf /var/lib/apt/lists/*

COPY scripts/build.sh /usr/local/bin/build-oww
RUN chmod 0755 /usr/local/bin/build-oww
ENTRYPOINT ["/usr/local/bin/build-oww"]
