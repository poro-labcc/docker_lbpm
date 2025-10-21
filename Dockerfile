# Use NVIDIA CUDA-devel as base (includes nvcc, CUDA headers/lib)
FROM nvidia/cuda:11.2.2-devel AS build

# Install build tools and MPI prerequisites
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-key adv --fetch-keys https://developer.download.nvidia.com/compute/cuda/repos/ubuntu1804/x86_64/3bf863cc.pub
RUN apt-key adv --fetch-keys https://developer.download.nvidia.com/compute/machine-learning/repos/ubuntu1804/x86_64/7fa2af80.pub
RUN apt update
RUN apt-get install -y wget unzip gfortran  openssh-client

ENV UCX_VERSION=1.19.0

RUN wget https://github.com/openucx/ucx/releases/download/v${UCX_VERSION}/ucx-${UCX_VERSION}.tar.gz

RUN tar -xvzf ucx-${UCX_VERSION}.tar.gz && \
    cd /ucx-${UCX_VERSION} && \
    ./configure --prefix=/usr \
                --with-rc --with-dc \
                --with-cuda=/usr/local/cuda && \
    make -j && make install && \
    cd .. && rm -rf ucx-${UCX_VERSION}*

ENV OMPI_VERSION=4.1.8
RUN wget https://download.open-mpi.org/release/open-mpi/v4.1/openmpi-${OMPI_VERSION}.tar.gz && \
    tar xzf openmpi-${OMPI_VERSION}.tar.gz && \
    cd openmpi-${OMPI_VERSION} && \
    ./configure --prefix=/usr \
                --with-cuda=/usr/local/cuda && \
    make -j && make install && \
    cd .. && rm -rf openmpi-${OMPI_VERSION}*

RUN wget https://zlib.net/zlib-1.3.1.tar.gz && \
    tar -xvzf zlib-1.3.1.tar.gz && \
    cd zlib-1.3.1 && \
    ./configure --prefix=/usr && \
    make -j && \
    make install && \
    cd .. && \
    rm zlib-1.3.1 -rf

RUN wget https://sourceforge.net/projects/hdf5.mirror/files/hdf5_1.14.6/hdf5-1.14.6.tar.gz/download -O hdf5-1.14.6.tar.gz && \
    tar -xvzf hdf5-1.14.6.tar.gz  && \
    cd hdf5-1.14.6  && \
    ./configure --prefix=/usr --enable-hl  && \
    make -j  && \
    make install  && \
    cd ..  && \
    rm hdf5-1.14.6* -rf

RUN wget https://codeload.github.com/poro-labcc/lbpm-dev/zip/refs/heads/dev -O lbpm-dev.zip && \
    unzip lbpm-dev.zip && \
    mv lbpm-dev-dev source

RUN wget https://github.com/Kitware/CMake/releases/download/v3.31.9/cmake-3.31.9-linux-x86_64.sh && \
    bash cmake-3.31.9-linux-x86_64.sh --skip-license --prefix=/usr

RUN  cmake \
    -S /source \
    -B /lbpm \
    -D CMAKE_CXX_COMPILER:PATH=mpicxx        \
    -D CMAKE_C_FLAGS="-g "         \
    -D CMAKE_CXX_FLAGS="-g "      \
    -D CMAKE_CXX_STANDARD=14       \
    -D MPIEXEC=mpirun                     \
    -D CMAKE_BUILD_TYPE:STRING=Debug     \
    -D HDF5_DIRECTORY=/usr  \
    -D HDF5_LIB="/usr/lib/libhdf5.a"       \
    -D USE_SILO=0                       \
    -D USE_TIMER=0 \
    -D CMAKE_CUDA_ARCHITECTURES=all \
    -D USE_CUDA=1 && \
    cd /lbpm && \
    make -j && \
    make install && \
    rm /source -rf && \
    cd /

FROM nvidia/cuda:11.2.2-runtime

RUN apt-key adv --fetch-keys https://developer.download.nvidia.com/compute/cuda/repos/ubuntu1804/x86_64/3bf863cc.pub
RUN apt-key adv --fetch-keys https://developer.download.nvidia.com/compute/machine-learning/repos/ubuntu1804/x86_64/7fa2af80.pub
RUN apt-get update && apt-get install -y gosu

COPY --from=build /lbpm /lbpm

RUN mkdir -p /cases && groupadd -g 1001 appgroup \
 && useradd -m -u 1001 -g appgroup appuser

RUN chown -R appuser:appgroup /lbpm /cases

COPY entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh

WORKDIR /app
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]
#USER appuser

