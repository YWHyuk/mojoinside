from std.gpu import global_idx
def vadd(a: UnsafePointer[Float32, MutAnyOrigin], b: UnsafePointer[Float32, MutAnyOrigin], c: UnsafePointer[Float32, MutAnyOrigin], n: Int):
    var i = Int(global_idx.x)
    if i < n:
        c[i] = a[i] + b[i]
def main():
    from std.gpu.host.compile import _compile_code, get_gpu_target
    comptime t = get_gpu_target["sm_80"]()
    print(_compile_code[vadd, emission_kind="asm", target=t]().asm)
