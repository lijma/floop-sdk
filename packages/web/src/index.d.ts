export interface FeedbackConfig { serverUrl: string; projectId: string; versionId: string; feedbackKey: string }
export interface Selection {
  selector: string;
  rect: { x: number; y: number; width: number; height: number };
  viewport: { width: number; height: number };
  page: string;
}
export interface FloopException {
  platform: "web" | "flutter";
  source: "caught" | "framework" | "async" | "error" | "rejection";
  type: "TimeoutException" | "TimeoutError" | "NetworkError" | "SocketException" |
    "FormatException" | "SyntaxError" | "RangeError" | "TypeError" |
    "StateError" | "FlutterError" | "Exception";
  frames: string[];
}
export interface Submission {
  anchor?: Selection | RegionSelection | null;
  exception?: FloopException | null;
  feedbackId?: string;
  body: string;
  context?: Record<string, unknown>;
  selection?: Selection | RegionSelection;
  attachments?: { id: string; contentType: "image/png" | "image/jpeg" | "image/webp"; data: string }[];
}
export function createFeedbackClient(config: FeedbackConfig): { submitFeedback(submission: Submission): Promise<{ feedbackId: string }> };
export function describeElement(element: Element): Selection;
export function selectElement(onSelect: (selection: Selection) => void, options?: { onHover?: (selection: Selection) => void; onCancel?: () => void }): () => void;
export interface RegionSelection {
  element: "region";
  rect: Selection["rect"];
  viewport: Selection["viewport"];
  page: string;
}
export function selectRegion(onSelect: (selection: RegionSelection) => void, options?: { onHover?: (rect: Selection["rect"]) => void; onCancel?: () => void }): () => void;
export function installErrorCollection(
  client: ReturnType<typeof createFeedbackClient>,
  options: { allowed: () => boolean; safeCanvas?: () => HTMLCanvasElement | null; target?: Window },
): {record(error: unknown): Promise<{feedbackId: string} | undefined>; uninstall(): void};
