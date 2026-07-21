from std.gpu import global_idx
from std.math import exp, sqrt
def transcend(a: UnsafePointer[Float32, MutAnyOrigin], c: UnsafePointer[Float32, MutAnyOrigin], n: Int):
    var i = Int(global_idx.x)
    if i < n:
        c[i] = exp(a[i]) + sqrt(a[i])
def main():
    from std.gpu.host.compile import _compile_code, get_gpu_target
    comptime t = get_gpu_target["sm_80"]()
    print(_compile_code[transcend, emission_kind="asm", target=t]().asm)
