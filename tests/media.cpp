// Run against the bundled Wine + DXMT. No MF sharing attribute is requested.
#include <windows.h>
#include <d3d11.h>
#include <d3d10.h>
#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <wrl/client.h>
#include <cstdio>
#include <cstdlib>

using Microsoft::WRL::ComPtr;
#define CHECK(expr) do { HRESULT hr_ = (expr); if (FAILED(hr_)) { \
    fprintf(stderr, "%s failed: %#lx\n", #expr, hr_); exit(1); } } while (0)

static void device(ComPtr<ID3D11Device> &dev, ComPtr<ID3D11DeviceContext> &ctx)
{
    CHECK(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr,
          D3D11_CREATE_DEVICE_BGRA_SUPPORT, nullptr, 0, D3D11_SDK_VERSION, &dev, nullptr, &ctx));
    ComPtr<ID3D10Multithread> mt;
    CHECK(dev.As(&mt));
    mt->SetMultithreadProtected(TRUE);
}

static void test(const wchar_t *url)
{
    ComPtr<ID3D11Device> src, dst;
    ComPtr<ID3D11DeviceContext> writer, reader;
    device(src, writer);
    device(dst, reader);
    ComPtr<IMFDXGIDeviceManager> manager;
    UINT token;
    CHECK(MFCreateDXGIDeviceManager(&token, &manager));
    CHECK(manager->ResetDevice(src.Get(), token));
    ComPtr<IMFAttributes> attrs;
    CHECK(MFCreateAttributes(&attrs, 2));
    CHECK(attrs->SetUnknown(MF_SOURCE_READER_D3D_MANAGER, manager.Get()));
    CHECK(attrs->SetUINT32(MF_SOURCE_READER_ENABLE_ADVANCED_VIDEO_PROCESSING, TRUE));
    ComPtr<IMFSourceReader> video;
    CHECK(MFCreateSourceReaderFromURL(url, attrs.Get(), &video));
    constexpr DWORD stream = MF_SOURCE_READER_FIRST_VIDEO_STREAM;
    CHECK(video->SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, FALSE));
    CHECK(video->SetStreamSelection(stream, TRUE));
    ComPtr<IMFMediaType> type;
    CHECK(MFCreateMediaType(&type));
    CHECK(type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video));
    CHECK(type->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_RGB32));
    CHECK(video->SetCurrentMediaType(stream, nullptr, type.Get()));
    unsigned frames = 0, first = 0;
    bool changed = false;
    LONGLONG previous = -1;
    for (unsigned i = 0; i < 150 && frames < 120; ++i)
    {
        DWORD flags;
        LONGLONG time;
        ComPtr<IMFSample> sample;
        CHECK(video->ReadSample(stream, 0, nullptr, &flags, &time, &sample));
        if (flags & (MF_SOURCE_READERF_ENDOFSTREAM | MF_SOURCE_READERF_ERROR)) break;
        if (!sample) continue;
        ++frames;
        if (frames != 1 && frames % 30) continue;

        ComPtr<IMFMediaBuffer> buffer;
        ComPtr<IMFDXGIBuffer> surface;
        ComPtr<ID3D11Texture2D> texture, opened, staging;
        ComPtr<IDXGIResource> resource;
        CHECK(sample->GetBufferByIndex(0, &buffer));
        CHECK(buffer.As(&surface));
        CHECK(surface->GetResource(IID_PPV_ARGS(&texture)));
        D3D11_TEXTURE2D_DESC desc;
        texture->GetDesc(&desc);
        CHECK(texture.As(&resource));
        HANDLE handle = nullptr;
        HRESULT hr = resource->GetSharedHandle(&handle);
        printf("frame=%u time=%lld %ux%u usage=%u misc=%#x GetSharedHandle=%#lx handle=%p\n",
               frames, time, desc.Width, desc.Height, desc.Usage, desc.MiscFlags, hr, handle);
        CHECK(hr);
        if (!handle || !(desc.MiscFlags & D3D11_RESOURCE_MISC_SHARED) || time <= previous) exit(2);
        previous = time;
        writer->Flush();
        CHECK(dst->OpenSharedResource(handle, IID_PPV_ARGS(&opened)));
        desc.Usage = D3D11_USAGE_STAGING;
        desc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
        desc.BindFlags = desc.MiscFlags = 0;
        CHECK(dst->CreateTexture2D(&desc, nullptr, &staging));
        reader->CopyResource(staging.Get(), opened.Get());
        D3D11_MAPPED_SUBRESOURCE map;
        CHECK(reader->Map(staging.Get(), 0, D3D11_MAP_READ, 0, &map));
        unsigned hash = 0;
        for (UINT y = 0; y < desc.Height; y += 8)
            for (UINT x = 0; x < desc.Width; x += 8)
                hash = hash * 31 + (((UINT *)((BYTE *)map.pData + y * map.RowPitch))[x] & 0xffffff);
        reader->Unmap(staging.Get(), 0);
        printf("cross-device RGB checksum=%08x\n", hash);
        if (frames == 1) first = hash;
        if (hash != first) changed = true;
    }
    if (frames != 120 || !changed) exit(3);
    puts("PASS: 120 video frames, changing pixels on second device");
}

int wmain(int argc, wchar_t **argv)
{
    if (argc != 2) return 4;
    setbuf(stdout, nullptr);
    CHECK(CoInitializeEx(nullptr, COINIT_MULTITHREADED));
    CHECK(MFStartup(MF_VERSION));
    test(argv[1]);
    CHECK(MFShutdown());
    CoUninitialize();
}
