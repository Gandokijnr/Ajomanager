export async function getFunctionErrorMessage(error: unknown, fallback: string): Promise<string> {
  if (error && typeof error === 'object' && 'context' in error) {
    const context = error.context;
    if (context instanceof Response) {
      try {
        const payload: unknown = await context.clone().json();
        if (payload && typeof payload === 'object' && 'error' in payload) {
          const message = payload.error;
          if (typeof message === 'string' && message.length > 0 && message.length <= 300) {
            return message;
          }
        }
      } catch {
        // Keep the safe fallback when the Edge Function did not return JSON.
      }
    }
  }

  return fallback;
}
