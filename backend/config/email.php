<?php
/**
 * Email Service using PHP built-in functions
 * Fundi Marketplace Backend
 * 
 * SMTP Configuration:
 * - Host: smtp.gmail.com
 * - Port: 465 (SSL) or 587 (TLS)
 * - Username: wenslause300@gmail.com
 * - App Password: trzo bean zyrc atni (with spaces)
 */

class EmailService {
    private static $instance = null;
    
    // SMTP Configuration
    private $smtpHost = 'smtp.gmail.com';
    private $smtpPort = 465;
    private $smtpUsername = 'wenslause300@gmail.com';
    private $smtpPassword = 'trzo bean zyrc atni';
    private $fromEmail = 'wenslause300@gmail.com';
    private $fromName = 'Fundi Marketplace';
    
    private function __construct() {}
    
    public static function getInstance() {
        if (self::$instance === null) {
            self::$instance = new EmailService();
        }
        return self::$instance;
    }
    
    /**
     * Send email via SMTP
     */
    private function sendViaSMTP($toEmail, $subject, $message) {
        // Try only with password without spaces (Gmail doesn't accept spaces)
        $password = str_replace(' ', '', $this->smtpPassword);
        error_log("SMTP: Attempting to send email to $toEmail");
        $result = $this->sendViaSMTPSimple($toEmail, $subject, $message, $password);
        error_log("SMTP: Result for $toEmail: " . ($result ? 'success' : 'failed'));
        return $result;
    }
    
    private function sendViaSMTPSimple($toEmail, $subject, $message, $password) {
        // Set socket timeout to 10 seconds
        ini_set('default_socket_timeout', 10);
        
        // Use stream_socket_client instead of fsockopen for better TLS support
        $context = stream_context_create([
            'ssl' => [
                'verify_peer' => false,
                'verify_peer_name' => false,
                'allow_self_signed' => true
            ]
        ]);
        
        $errno = 0;
        $errstr = '';
        
        // Connect using stream_socket_client
        $socket = @stream_socket_client(
            'ssl://' . $this->smtpHost . ':' . $this->smtpPort,
            $errno,
            $errstr,
            10,
            STREAM_CLIENT_CONNECT,
            $context
        );
        
        if (!$socket) {
            error_log("SMTP Connection Error: $errstr ($errno)");
            return false;
        }
        
        // Read greeting
        $response = fgets($socket, 515);
        if (substr($response, 0, 3) !== '220') {
            error_log("SMTP Greeting Error: $response");
            fclose($socket);
            return false;
        }
        
        // EHLO
        fputs($socket, "EHLO " . $this->smtpHost . "\r\n");
        $response = $this->readResponse($socket);
        if (substr($response, 0, 3) !== '250') {
            error_log("SMTP EHLO Error: $response");
            fclose($socket);
            return false;
        }
        
        // AUTH LOGIN
        fputs($socket, "AUTH LOGIN\r\n");
        $response = $this->readResponse($socket);
        if (substr($response, 0, 3) !== '334') {
            error_log("SMTP AUTH LOGIN Error: $response");
            fclose($socket);
            return false;
        }
        
        // Username
        fputs($socket, base64_encode($this->smtpUsername) . "\r\n");
        $response = $this->readResponse($socket);
        if (substr($response, 0, 3) !== '334') {
            error_log("SMTP Username Error: $response");
            fclose($socket);
            return false;
        }
        
        // Password
        fputs($socket, base64_encode($password) . "\r\n");
        $response = $this->readResponse($socket);
        
        if (substr($response, 0, 3) !== '235') {
            error_log("SMTP Auth Error: $response");
            fclose($socket);
            return false;
        }
        
        // MAIL FROM
        fputs($socket, "MAIL FROM:<" . $this->fromEmail . ">\r\n");
        $response = $this->readResponse($socket);
        if (substr($response, 0, 3) !== '250') {
            error_log("SMTP MAIL FROM Error: $response");
            fclose($socket);
            return false;
        }
        
        // RCPT TO
        fputs($socket, "RCPT TO:<" . $toEmail . ">\r\n");
        $response = $this->readResponse($socket);
        if (substr($response, 0, 3) !== '250') {
            error_log("SMTP RCPT TO Error: $response");
            fclose($socket);
            return false;
        }
        
        // DATA
        fputs($socket, "DATA\r\n");
        $response = $this->readResponse($socket);
        if (substr($response, 0, 3) !== '354') {
            error_log("SMTP DATA Error: $response");
            fclose($socket);
            return false;
        }
        
        // Email headers and body
        $email = "From: {$this->fromName} <{$this->fromEmail}>\r\n";
        $email .= "To: {$toEmail}\r\n";
        $email .= "Subject: {$subject}\r\n";
        $email .= "MIME-Version: 1.0\r\n";
        $email .= "Content-Type: text/html; charset=UTF-8\r\n";
        $email .= "\r\n";
        $email .= $message;
        $email .= "\r\n.";
        
        fputs($socket, $email);
        $response = $this->readResponse($socket);
        
        if (substr($response, 0, 3) !== '250') {
            error_log("SMTP Send Error: $response");
            fclose($socket);
            return false;
        }
        
        // QUIT
        fputs($socket, "QUIT\r\n");
        fclose($socket);
        
        return true;
    }
    
    private function readResponse($socket) {
        $response = '';
        while ($str = fgets($socket, 515)) {
            $response .= $str;
            if (substr($str, 3, 1) == ' ') break;
        }
        return $response;
    }
    
    /**
     * Send email to user
     */
    public function sendEmail($toEmail, $toName, $subject, $bodyHtml, $bodyText = '') {
        error_log("sendEmail called: to=$toEmail, subject=$subject");
        
        // Wrap body in HTML template
        $fullHtml = $this->getHtmlTemplate($toName, $bodyHtml);
        
        $result = $this->sendViaSMTP($toEmail, $subject, $fullHtml);
        
        error_log("sendViaSMTP returned: " . ($result ? 'true' : 'false'));
        
        // Clean any output buffers
        while (ob_get_level()) {
            ob_end_clean();
        }
        
        return $result;
    }
    
    private function getHtmlTemplate($name, $content) {
        return '
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="UTF-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <style>
                body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; }
                .container { max-width: 600px; margin: 0 auto; padding: 20px; }
                .header { background: linear-gradient(135deg, #B87333, #CD7F32); color: white; padding: 30px; text-align: center; }
                .header h1 { margin: 0; font-size: 24px; }
                .content { padding: 30px; background: #f9f9f9; }
                .content h2 { color: #2C2C2C; margin-top: 0; }
                .content p { margin: 10px 0; }
                .btn { display: inline-block; padding: 12px 30px; background: #B87333; color: white; text-decoration: none; border-radius: 5px; margin-top: 20px; }
                .message-box { background: white; padding: 20px; border-left: 4px solid #B87333; margin: 20px 0; }
                .warning { background: #fff3cd; padding: 15px; border-left: 4px solid #ffc107; margin: 20px 0; }
                .footer { padding: 20px; text-align: center; color: #666; font-size: 12px; background: #f5f5f5; }
            </style>
        </head>
        <body>
            <div class="container">
                <div class="header">
                    <h1>Fundi Marketplace</h1>
                </div>
                <div class="content">
                    ' . $content . '
                </div>
                <div class="footer">
                    <p>&copy; ' . date('Y') . ' Fundi Marketplace. All rights reserved.</p>
                </div>
            </div>
        </body>
        </html>
        ';
    }
    
    /**
     * Send welcome email after registration
     */
    public function sendWelcomeEmail($user) {
        $subject = 'Welcome to Fundi Marketplace!';
        
        $content = "
            <h2>Hi {$user['name']},</h2>
            <p>Thank you for joining Fundi Marketplace! We're excited to have you as a <strong>" . ucfirst($user['role']) . "</strong>.</p>
            <p>With your account, you can:</p>
            <ul>
                <li>Find skilled fundis for your projects</li>
                <li>Post jobs and receive applications</li>
                <li>Track your projects in one place</li>
                <li>Connect with professionals</li>
            </ul>
            <p>Get started by completing your profile and exploring available fundis!</p>
            <a href='https://fundi-marketplace.com' class='btn'>Get Started</a>
        ";
        
        return $this->sendEmail($user['email'], $user['name'], $subject, $content);
    }
    
    /**
     * Send message notification email
     */
    public function sendMessageNotification($recipient, $sender, $messagePreview) {
        $subject = 'New Message from ' . $sender['name'] . ' - Fundi Marketplace';
        
        $content = "
            <h2>Hi {$recipient['name']},</h2>
            <p>You have received a new message from <strong>{$sender['name']}</strong>.</p>
            
            <div class='message-box'>
                <p><strong>Message:</strong></p>
                <p>" . htmlspecialchars($messagePreview) . "</p>
            </div>
            
            <p>Log in to your account to view and respond to this message.</p>
            
            <a href='https://fundi-marketplace.com/login' class='btn'>View Message</a>
        ";
        
        return $this->sendEmail($recipient['email'], $recipient['name'], $subject, $content);
    }
    
    /**
     * Send password reset email
     */
    public function sendPasswordResetEmail($user, $resetToken) {
        error_log("sendPasswordResetEmail called for: " . $user['email']);
        $subject = 'Password Reset Request - Fundi Marketplace';
        $resetLink = "https://fundi-marketplace.com/reset-password?token=" . $resetToken;
        
        $content = "
            <h2>Hi {$user['name']},</h2>
            <p>We received a request to reset your password. Click the button below to create a new password:</p>
            
            <a href='{$resetLink}' class='btn'>Reset Password</a>
            
            <div class='warning'>
                <strong>Important:</strong>
                <ul>
                    <li>This link will expire in 1 hour</li>
                    <li>If you didn't request this, please ignore this email</li>
                    <li>Never share this link with anyone</li>
                </ul>
            </div>
            
            <p>If the button doesn't work, copy and paste this link into your browser:</p>
            <p><a href='{$resetLink}'>{$resetLink}</a></p>
        ";
        
        $result = $this->sendEmail($user['email'], $user['name'], $subject, $content);
        error_log("sendPasswordResetEmail result: " . ($result ? 'success' : 'failed'));
        return $result;
    }
    
    /**
     * Send job application notification to client
     */
    public function sendJobApplicationNotification($recipient, $applicant, $job) {
        $subject = 'New Application for ' . $job['title'] . ' - Fundi Marketplace';
        
        $content = "
            <h2>Hi {$recipient['name']},</h2>
            <p>You have received a new application for your job <strong>{$job['title']}</strong>.</p>
            
            <div class='message-box'>
                <h3>Applicant: {$applicant['name']}</h3>
                <p><strong>Title:</strong> {$applicant['title']}</p>
                <p><strong>Rating:</strong> {$applicant['rating']} stars ({$applicant['review_count']} reviews)</p>
                <p><strong>Jobs Completed:</strong> {$applicant['jobs_completed']}</p>
            </div>
            
            <a href='https://fundi-marketplace.com/dashboard/applications/{$job['id']}' class='btn'>View Application</a>
        ";
        
        return $this->sendEmail($recipient['email'], $recipient['name'], $subject, $content);
    }
    
    /**
     * Send application accepted notification to fundi
     */
    public function sendApplicationAcceptedNotification($recipient, $job) {
        $subject = 'Your Application was Accepted! - Fundi Marketplace';
        
        $content = "
            <h2>Hi {$recipient['name']},</h2>
            
            <div class='message-box' style='border-color: #28a745;'>
                <p>Congratulations! Your application for</p>
                <h3>{$job['title']}</h3>
                <p>has been <strong style='color: #28a745;'>ACCEPTED</strong></p>
            </div>
            
            <p>You can now start working on this job. Contact the client to discuss the details.</p>
            
            <a href='https://fundi-marketplace.com/dashboard/jobs' class='btn'>View Job Details</a>
        ";
        
        return $this->sendEmail($recipient['email'], $recipient['name'], $subject, $content);
    }
    
    /**
     * Send application rejected notification to fundi
     */
    public function sendApplicationRejectedNotification($recipient, $job) {
        $subject = 'Application Update - Fundi Marketplace';
        
        $content = "
            <h2>Hi {$recipient['name']},</h2>
            
            <div class='message-box' style='border-color: #dc3545;'>
                <p>Your application for</p>
                <h3>{$job['title']}</h3>
                <p>was <strong style='color: #dc3545;'>NOT SELECTED</strong></p>
            </div>
            
            <p>Don't worry! There are many other opportunities available. Keep applying to jobs that match your skills.</p>
            
            <a href='https://fundi-marketplace.com/dashboard/jobs' class='btn'>Browse More Jobs</a>
        ";
        
        return $this->sendEmail($recipient['email'], $recipient['name'], $subject, $content);
    }
}

// Helper function to get email service
function getEmailService() {
    return EmailService::getInstance();
}
