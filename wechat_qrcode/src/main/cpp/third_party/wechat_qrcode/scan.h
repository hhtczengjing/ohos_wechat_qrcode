#ifndef __SCAN__
#define __SCAN__

#include <iostream>
#include "wechat_qrcode.hpp"

using namespace std;
using namespace cv;

class WeChatScan {
public:
    
    ~WeChatScan(){
        std::cout<<"destructor called!"<<std::endl;
    }
    
    static WeChatScan& get_instance(string dp, string dc, string sp, string sc){
        static WeChatScan instance;
        if (instance.detector == nullptr){
            try {
                instance.detector = makePtr<wechat_qrcode::WeChatQRCode>(dp, dc,
                                                                         sp, sc);
                cout << "single instance init success!" << endl;
            }
            catch (const std::exception& e) {
                cout <<
                    "\n---------------------------------------------------------------\n"
                    "Failed to initialize WeChatQRCode.\n"
                    "Please, download 'detector.*' and 'sr.*' from\n"
                    "https://github.com/WeChatCV/opencv_3rdparty/tree/wechat_qrcode\n"
                    "and put them into the current directory.\n"
                    "---------------------------------------------------------------\n";
                cout << e.what() << endl;
            }
        }
        return instance;
    }

    string scanByWeChat(Mat inputImg, std::vector<std::string>& res1, vector<Mat>& res2) {
		// 二维码检测
		vector<Mat> points;
        CV_WRAP std::vector<std::string> result;
        // 增加try catch避免崩溃
        try {
            if (detector != nullptr) {
                result = detector->detectAndDecode(inputImg, points);
            }
            res1 = result;
            res2 = points;
            return "";
        }
        catch (const std::exception& e) {
            return "[WeChatQRCode] Failed: " + std::string(e.what());
        }
	}
    
protected:
private:
	cv::Ptr<wechat_qrcode::WeChatQRCode> detector;
};

#endif
