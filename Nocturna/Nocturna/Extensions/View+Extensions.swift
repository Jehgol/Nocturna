import SwiftUI

extension View {
    /// Apply standard card styling
    func cardStyle() -> some View {
        self
            .background(AppColors.cardBackground)
            .cornerRadius(UIMetrics.cardCornerRadius)
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    /// Apply standard button styling
    func primaryButtonStyle() -> some View {
        self
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(AppColors.primaryPurple)
            .cornerRadius(UIMetrics.buttonCornerRadius)
    }

    /// Apply secondary button styling
    func secondaryButtonStyle() -> some View {
        self
            .font(.headline)
            .foregroundColor(AppColors.primaryPurple)
            .frame(maxWidth: .infinity)
            .padding()
            .background(AppColors.primaryPurple.opacity(0.2))
            .cornerRadius(UIMetrics.buttonCornerRadius)
    }

    /// Apply destructive button styling
    func destructiveButtonStyle() -> some View {
        self
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(AppColors.errorRed)
            .cornerRadius(UIMetrics.buttonCornerRadius)
    }

    /// Add haptic feedback
    func hapticFeedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) -> some View {
        self.onTapGesture {
            let generator = UIImpactFeedbackGenerator(style: style)
            generator.impactOccurred()
        }
    }

    /// Animate on appear
    @ViewBuilder
    func animateOnAppear(delay: Double = 0) -> some View {
        self.modifier(AnimateOnAppear(delay: delay))
    }

    /// Conditional modifier
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }

    /// Hide keyboard
    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Animate On Appear Modifier
struct AnimateOnAppear: ViewModifier {
    let delay: Double
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 20)
            .onAppear {
                withAnimation(.easeOut(duration: UIMetrics.animationDuration).delay(delay)) {
                    appeared = true
                }
            }
    }
}

// MARK: - Loading Modifier
struct LoadingModifier: ViewModifier {
    let isLoading: Bool

    func body(content: Content) -> some View {
        ZStack {
            content
                .disabled(isLoading)
                .blur(radius: isLoading ? 3 : 0)

            if isLoading {
                ProgressView()
                    .scaleEffect(1.5)
                    .progressViewStyle(CircularProgressViewStyle(tint: AppColors.primaryPurple))
            }
        }
    }
}

extension View {
    func loading(_ isLoading: Bool) -> some View {
        self.modifier(LoadingModifier(isLoading: isLoading))
    }
}
