from std.gpu import global_idx
from std.gpu.primitives.warp import sum as warp_sum
def warp_reduce(a: UnsafePointer[Float32, MutAnyOrigin], res: UnsafePointer[Float32, MutAnyOrigin], n: Int):
    var i = Int(global_idx.x)
    var v = Float32(0)
    if i < n:
        v = a[i]
    var s = warp_sum(v)
    if i < n:
        res[i] = s
def main():
    from std.gpu.host.compile import _compile_code, get_gpu_target
    comptime t = get_gpu_target["sm_80"]()
    print(_compile_code[warp_reduce, emission_kind="asm", target=t]().asm)
