#ifdef _WIN32
#include "WindowsHID.h"
#include <windows.h>
#include <stdlib.h>

// HidD calls are synchronous. The calling thread can give up without
// destroying a buffer, releasing the sample lock or closing an active HID.
typedef struct {
    void (*operation)(void *, int);
    void *context;
    volatile LONG references;
    volatile LONG cancelled;
} Sample;

static __declspec(thread) Sample *current;

int viper_cancelled(void) {
    return current && InterlockedCompareExchange(&current->cancelled, 0, 0);
}

static void release(Sample *sample) {
    if (!InterlockedDecrement(&sample->references)) free(sample);
}

static DWORD WINAPI run(void *argument) {
    Sample *sample = current = argument;
    HANDLE lock = CreateMutexW(NULL, FALSE, L"Global\\ViperBar.Battery.1");
    DWORD wait = lock ? WaitForSingleObject(lock, 1000) : WAIT_FAILED;
    int acquired = wait == WAIT_OBJECT_0 || wait == WAIT_ABANDONED;
    int status = acquired ? VIPER_OK : wait == WAIT_TIMEOUT ? VIPER_BUSY : VIPER_FAILED;
    sample->operation(sample->context, viper_cancelled() ? VIPER_FAILED : status);
    if (acquired) ReleaseMutex(lock);
    if (lock) CloseHandle(lock);
    current = NULL;
    release(sample);
    return 0;
}

int viper_sample(void (*operation)(void *, int), void *context) {
    Sample *sample = calloc(1, sizeof(*sample));
    if (sample) {
        sample->operation = operation;
        sample->context = context;
        sample->references = 2;
        HANDLE thread = CreateThread(NULL, 0, run, sample, 0, NULL);
        if (thread) {
            DWORD result = WaitForSingleObject(thread, 3500);
            if (result != WAIT_OBJECT_0) {
                InterlockedExchange(&sample->cancelled, 1);
                CancelSynchronousIo(thread); // Best effort, not a completion signal.
            }
            CloseHandle(thread);
            release(sample);
            return result == WAIT_OBJECT_0 ? VIPER_OK : VIPER_FAILED;
        }
        free(sample);
    }
    operation(context, VIPER_FAILED);
    return VIPER_FAILED;
}

void viper_delay(uint16_t milliseconds) { Sleep(milliseconds); }
#endif
