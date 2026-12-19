import SwiftUI

struct SignInView: View {
    @Environment(AppModel.self) private var model
    @State private var tokenText = ""
    @State private var hideToken = true

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                header
                signInCard
                instructionsCard
                Text("توکن فقط در Keychain همین گوشی ذخیره می‌شود و جایی فرستاده نمی‌شود.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder.fill")
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.top, 28)
            Text("GitPocket")
                .font(.largeTitle.bold())
            Text("مخزن‌ها و فایل‌های گیت‌هابت را ببین و راحت دانلود کن")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ورود با توکن گیت‌هاب")
                .font(.headline)

            HStack(spacing: 8) {
                Group {
                    if hideToken {
                        SecureField("ghp_...", text: $tokenText)
                    } else {
                        TextField("ghp_...", text: $tokenText)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(.body, design: .monospaced))

                Button {
                    hideToken.toggle()
                } label: {
                    Image(systemName: hideToken ? "eye" : "eye.slash")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(hideToken ? "نشان دادن توکن" : "مخفی کردن توکن")
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let error = model.signInError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                Task { await model.signIn(rawToken: tokenText) }
            } label: {
                HStack(spacing: 8) {
                    if model.isSigningIn {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(model.isSigningIn ? "داره وارد می‌شه…" : "ورود")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.isSigningIn || tokenText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Link(destination: AppInfo.tokenPageURL) {
                Label("ساخت توکن در گیت‌هاب", systemImage: "safari")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 4)
    }

    private var instructionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("چطور توکن بسازم؟")
                .font(.headline)
            step(1, "روی «ساخت توکن در گیت‌هاب» بزن و با اکانتت وارد شو.")
            step(2, "توکن کلاسیک با دسترسی repo بساز (برای مخزن‌های خصوصی لازمه) و کپی کن.")
            step(3, "برگرد به همین برنامه، توکن را در کادر بالا بچسبان و «ورود» را بزن.")
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 4)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor, in: Circle())
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
