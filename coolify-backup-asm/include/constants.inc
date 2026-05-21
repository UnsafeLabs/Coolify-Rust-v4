; Buffer sizes and magic constants
%define RING_BUFFER_SIZE        65536
%define CONTROL_SIZE            64
%define CHUNK_SIZE              8388608  ; 8MB
%define MAX_ARGS                64
%define MAX_ARG_LEN             4096
%define HASH_TABLE_SIZE         4096     ; LZ4 hash table entries
%define MAX_RETRIES             3
%define BACKOFF_1S              1000000000
%define BACKOFF_2S              2000000000
%define BACKOFF_4S              4000000000
%define TIMEOUT_DEFAULT         3600     ; 1 hour
%define S3_CHUNK_SIZE           8388608  ; 8MB S3 parts
%define MAX_STACK_SIZE          65536    ; 64KB stack

; Exit codes
%define EXIT_SUCCESS            0
%define EXIT_FAILURE            1
%define EXIT_USAGE              3
%define EXIT_SIGTERM            143

; Ring buffer control offsets
%define CTRL_WRITE_POS          0
%define CTRL_READ_POS           8
%define CTRL_WATERMARK          16
%define CTRL_FLAGS              24
%define CTRL_BYTES_TOTAL        32
%define CTRL_STAGE_ID           40

; Ring buffer flags
%define RB_EOF                  1
%define RB_ERROR                2
%define RB_FLUSH                4

; File open flags
%define O_RDONLY                0
%define O_WRONLY                1
%define O_RDWR                  2
%define O_CREAT                 0100
%define O_TRUNC                 01000
%define O_APPEND                02000
%define O_CLOEXEC               02000000

; Protection flags for mmap
%define PROT_READ               1
%define PROT_WRITE              2
%define PROT_EXEC               4
%define MAP_PRIVATE             2
%define MAP_ANONYMOUS           32

; Signal numbers
%define SIGCHLD                 17
%define SIGTERM                 15
%define SIGALRM                 14
%define SIGPIPE                 13
%define SIGUSR1                 10
%define SIGKILL                 9
