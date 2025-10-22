# Etapa 1: build
FROM nvidia/cuda:11.2.2-devel-ubuntu20.04 AS build
ENV DEBIAN_FRONTEND=noninteractive
ENV UCX_VERSION=1.19.0
ENV OMPI_VERSION=4.1.8

RUN apt-get update && \
    apt-get install -y wget unzip gfortran build-essential cmake openssh-client && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /tmp

# UCX
RUN wget -q https://github.com/openucx/ucx/releases/download/v${UCX_VERSION}/ucx-${UCX_VERSION}.tar.gz && \
    tar -xzf ucx-${UCX_VERSION}.tar.gz && cd ucx-${UCX_VERSION} && \
    ./configure --prefix=/opt/dep --with-cuda=/usr/local/cuda && make -j && make install

# OpenMPI
RUN wget -q https://download.open-mpi.org/release/open-mpi/v4.1/openmpi-${OMPI_VERSION}.tar.gz && \
    tar -xzf openmpi-${OMPI_VERSION}.tar.gz && cd openmpi-${OMPI_VERSION} && \
    ./configure --prefix=/opt/dep --with-cuda=/usr/local/cuda && make -j && make install

# HDF5 + zlib
RUN wget -q https://zlib.net/zlib-1.3.1.tar.gz && \
    tar -xzf zlib-1.3.1.tar.gz && cd zlib-1.3.1 && \
    ./configure --prefix=/opt/dep && make -j && make install

RUN wget -q https://sourceforge.net/projects/hdf5.mirror/files/hdf5_1.14.6/hdf5-1.14.6.tar.gz/download -O hdf5.tar.gz && \
    tar -xzf hdf5.tar.gz && cd hdf5-1.14.6 && \
    ./configure --prefix=/opt/dep --enable-hl && make -j && make install

ENV PATH=/opt/dep/bin:$PATH
ENV LIBRARY_PATH=/opt/dep/lib:$LIBRARY_PATH
ENV LD_LIBRARY_PATH=/opt/dep/lib:$LD_LIBRARY_PATH
ENV C_INCLUDE_PATH=/opt/dep/lib:$C_INCLUDE_PATH
ENV CPLUS_INCLUDE_PATH=/opt/dep/lib:$CPLUS_INCLUDE_PATH


# App build
RUN wget -q https://github.com/poro-labcc/lbpm-dev/archive/refs/heads/dev.zip -O lbpm.zip && \
    unzip lbpm.zip -d / && \ 
    cmake \
    -S /lbpm-dev-dev \
    -B /lbpm \
    -D CMAKE_CXX_COMPILER:PATH=mpicxx        \
    -D CMAKE_C_FLAGS="-g "         \
    -D CMAKE_CXX_FLAGS="-g "      \
    -D CMAKE_CXX_STANDARD=14       \
    -D MPIEXEC=mpirun                     \
    -D CMAKE_BUILD_TYPE:STRING=Debug     \
    -D HDF5_DIRECTORY=/usr  \
    -D HDF5_LIB="/usr/lib/libhdf5.a"       \
    -D USE_SILO=1                       \
    -D USE_TIMER=0 \
    -D CMAKE_CUDA_ARCHITECTURES=all \
    -D USE_CUDA=0 && \
    cd /lbpm && \
    make -j && \
    make install && \
    rm /lbpm-dev-dev -rf && \
    cd /

#
## Etapa 2: runtime mínima
FROM nvidia/cuda:11.2.2-base-ubuntu20.04
RUN apt-get update && apt-get install -y gosu openssh-client && rm -rf /var/lib/apt/lists/*

COPY --from=build /usr/local/cuda/lib64/libcuda.so.1 /usr/local/cuda/lib64/libcuda.so.1 
COPY --from=build /usr/local/cuda/lib64/libcuda.dylib /usr/local/cuda/lib64/libcuda.dylib
COPY --from=build /opt/dep /opt/dep
COPY --from=build /lbpm /lbpm

ENV PATH=/opt/dep/bin:/lbpm/tests:$PATH
ENV LIBRARY_PATH=/opt/dep/lib:$LIBRARY_PATH
ENV LD_LIBRARY_PATH=/opt/dep/lib:$LD_LIBRARY_PATH
ENV C_INCLUDE_PATH=/opt/dep/lib:$C_INCLUDE_PATH
ENV CPLUS_INCLUDE_PATH=/opt/dep/lib:$CPLUS_INCLUDE_P

RUN mkdir -p /cases && groupadd -g 1001 appgroup \
 && useradd -m -u 1001 -g appgroup appuser

RUN chown -R appuser:appgroup /lbpm /cases

COPY entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh

WORKDIR /app
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]
#USER appuser
#]
