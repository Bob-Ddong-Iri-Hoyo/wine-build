// Test the ICD used by Windows applications that probe Vulkan alongside DXMT.
#include <windows.h>
#include <stdio.h>
#define VK_NO_PROTOTYPES
#include <vulkan/vulkan_core.h>

int main(void)
{
    HMODULE library = LoadLibraryW(L"vulkan-1.dll");
    if (!library) return 1;
    PFN_vkCreateInstance create = (PFN_vkCreateInstance)GetProcAddress(library, "vkCreateInstance");
    PFN_vkEnumeratePhysicalDevices devices = (PFN_vkEnumeratePhysicalDevices)GetProcAddress(library, "vkEnumeratePhysicalDevices");
    PFN_vkDestroyInstance destroy = (PFN_vkDestroyInstance)GetProcAddress(library, "vkDestroyInstance");
    if (!create || !devices || !destroy) return 2;
    VkInstance instance;
    VkInstanceCreateInfo info = {.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};
    VkResult result = create(&info, NULL, &instance);
    if (result != VK_SUCCESS) {
        printf("vkCreateInstance failed %d\n", result);
        return 3;
    }
    uint32_t count = 0;
    result = devices(instance, &count, NULL);
    destroy(instance, NULL);
    printf("Vulkan devices: %u\n", count);
    return result != VK_SUCCESS || !count;
}
