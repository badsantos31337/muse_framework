int f1(int);
int f2(int);
int f3(int);
int f4(int);
int f5(int);
int f6(int);
int f7(int);
int f8(int);
int f9(int);
int f10(int);
int f11(int);
int f12(int);
int f13(int);
int f14(int);
int f15(int);
int f16(int);
int f17(int);
int f18(int);
int f19(int);
int f20(int);
#include <cstdio>
#include <cstdlib>
#include <cassert>
int main(int argc, char** argv) {
    int s = 0;
    s += f1(1);
    s += f2(1);
    s += f3(1);
    s += f4(1);
    s += f5(1);
    s += f6(1);
    s += f7(1);
    s += f8(1);
    s += f9(1);
    s += f10(1);
    s += f11(1);
    s += f12(1);
    s += f13(1);
    s += f14(1);
    s += f15(1);
    s += f16(1);
    s += f17(1);
    s += f18(1);
    s += f19(1);
    s += f20(1);
    if (argc > 1) {
        volatile char* p = (char*)malloc(4);
        p[argc + 3] = 1; // heap-buffer-overflow, ASan has to report it
        free((void*)p);
    }
    printf("sum %d\n", s);
    return 0;
}
