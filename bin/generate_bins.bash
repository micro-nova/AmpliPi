#!/bin/bash
set -e # stop on error

# get directory that the script exists in
cd "$( dirname "$0" )"


helptext="Usage: generate_bins.bash [OPTION]...
Build binaries that are packaged with AmpliPi for several different architectures.
This builds binaries on a Pi for now, TODO: cross compile everything!

  --only-local: Only build local binaries (the pi takes awhile)
  -h, --help: Print this help text.
"

#TODO: add building and cross building spotifyd

local_only=false
while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --only-local) local_only=true ;;
    -h|--help) printf "$helptext"; exit 0 ;;
    *)  printf "Unknown parameter passed: $1\n\n"
        printf "$helptext"
        exit 1
      ;;
  esac
  shift
done

function build {
  git_installed=$(sudo apt list --installed 2> /dev/null | grep git/ -c)
  if [ 0 -eq "${git_installed}" ]; then
    echo "installing git"
    sudo apt update && sudo apt install -y git
  else
    echo "git already installed"
  fi

  # build-essential and autoconf are required to make the metadata reader
  be_installed=$(sudo apt list --installed 2> /dev/null | grep build-essential -c)
  if [ 0 -eq "${be_installed}" ]; then
    echo "installing build-essential"
    sudo apt update && sudo apt install -y build-essential
  else
    echo "build-essential already installed"
  fi

  autoconf_installed=$(sudo apt list --installed 2> /dev/null | grep autoconf -c)
  if [ 0 -eq "${autoconf_installed}" ]; then
    echo "installing autoconf"
    sudo apt update && sudo apt install -y autoconf
  else
    echo "autoconf already installed"
  fi

  # install a bunch of packages required by shaairport-sync with airplay2 support
  sudo apt install --no-install-recommends xmltoman automake libtool \
    libpopt-dev libconfig-dev libasound2-dev avahi-daemon libavahi-client-dev libssl-dev libsoxr-dev \
    libplist-dev libsodium-dev libavutil-dev libavcodec-dev libavformat-dev libswresample-dev uuid-dev xxd libgcrypt-dev \
    libglib2.0-dev systemd-dev

  pushd $(mktemp --directory)
    # build shairport-sync-metadata-reader
    git clone https://github.com/micronova-jb/shairport-sync-metadata-reader.git
    cd shairport-sync-metadata-reader
    autoreconf -if
    ./configure
    make
    cd ..

    # build shairport-sync with airplay2 support
    # keep the nqptp pin in scripts/configure.py on the same SMI version as this release
    git clone --branch 5.6.3 --depth 1 https://github.com/mikebrady/shairport-sync.git
    cd shairport-sync
    autoreconf -if
    ./configure --sysconfdir=/etc --with-alsa --with-soxr --with-avahi --with-ssl=openssl --with-airplay-2 --with-metadata --with-mpris-interface
    make

    # copy the generated bins to a common directory
    mkdir -p ../bins
    cd ../bins
    cp ../shairport-sync-metadata-reader/shairport-sync-metadata-reader .
    cp ../shairport-sync/shairport-sync ./shairport-sync-ap2

    # clean then build shairport-sync without airplay2 support
    cd ../shairport-sync
    make clean
    ./configure --sysconfdir=/etc --with-alsa --with-soxr --with-avahi --with-ssl=openssl --with-ffmpeg --with-metadata --with-mpris-interface
    make

    # copy the generated bins to a common directory
    cd ../bins
    cp ../shairport-sync/shairport-sync .

    # report success, with the filepath to the built binary (so the remote version of this script can copy the file)
    echo "success=$(pwd)"

    # export the working directory so we can use it locally
    export bin_dir=$(pwd)
  popd
}

if [[ ! -d '/home/pi' ]] ; then
  if ! $local_only; then
    # copy this script to the amplipi
    # check if RPI_IP_ADDRESS is set
    if [[ -z "${RPI_IP_ADDRESS}" ]]; then
      echo ""
      echo "Please set RPI_IP_ADDRESS, for example:"
      echo -e '\033[1;32mexport RPI_IP_ADDRESS=amplipi.local\033[0m'
      echo "for ssh key access"
      echo -e '\033[1;32mexport RPI_IP_ADDRESS=pi@amplipi.local\033[0m'
      echo ""
      exit 1
    fi
    echo "copying this script to the amplipi"
    scp generate_bins.bash ${RPI_IP_ADDRESS}:
    echo "building the files on the amplipi"
    x=$(ssh $RPI_IP_ADDRESS "source generate_bins.bash | grep 'success=' | sed 's/success=//'")
    if [[ -z "$x" ]] ; then
      echo "failed to build binaries, try running this script directly on the pi to debug"
      exit -1
    fi
    scp $RPI_IP_ADDRESS:$x/* arm64/
  fi
  # build files locally
  build
  cp $bin_dir/* x64/
  echo "done building bins!"
  exit
fi

# build binaries on the pi
build
